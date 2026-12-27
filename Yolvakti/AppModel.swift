import AppKit
import Observation
import WidgetKit
import YolvaktiCore

@Observable
final class AppModel {
    private(set) var snapshot: Snapshot?
    private(set) var isMeasuring = false
    private(set) var problem: String?
    private(set) var isWatching = false

    var settings: WatchSettings {
        didSet {
            guard settings != oldValue else { return }
            store.settings = settings
            if settings.destination != oldValue.destination || settings.origin != oldValue.origin {
                snapshot = nil
                store.snapshot = nil
                store.alertState = AlertState()
                lastAutomatic = nil
                WidgetCenter.shared.reloadAllTimelines()
            } else if settings.thresholdMinutes != oldValue.thresholdMinutes || settings.rule != oldValue.rule {
                store.alertState = AlertState()
            }
            reschedule(after: .milliseconds(600))
        }
    }

    @ObservationIgnored private let store = SharedStore()
    @ObservationIgnored private let location = LocationService()
    @ObservationIgnored private let notifier = Notifier()
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var lastAutomatic: Date?
    @ObservationIgnored private var lastFromLink = Date.distantPast
    @ObservationIgnored private var activity: (any NSObjectProtocol)?

    init() {
        settings = store.settings
        snapshot = store.snapshot
    }

    var menuBarText: String? {
        guard isWatching, let text = snapshot?.shortText else { return nil }
        return String(localized: "\(text) min")
    }

    var statusText: String {
        if settings.destination == nil { return String(localized: "Choose a destination to begin") }
        if settings.isPaused { return String(localized: "Monitoring is paused") }
        if let window = settings.window(containing: .now) {
            return String(localized: "Monitoring until \(window.end.formatted(date: .omitted, time: .shortened))")
        }
        guard let next = settings.nextStart(after: .now) else { return String(localized: "No monitoring days selected") }
        return String(localized: "Next: \(next.formatted(.dateTime.weekday(.wide).hour().minute()))")
    }

    func start() {
        location.onAuthorizationChange = { [weak self] in
            self?.lastAutomatic = nil
            self?.reschedule()
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(clockMayHaveMoved), name: NSWorkspace.didWakeNotification, object: nil)
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(clockMayHaveMoved), name: name, object: nil)
        }
        reschedule()
    }

    @objc private func clockMayHaveMoved() {
        // Give the network a moment to come back after waking.
        reschedule(after: .seconds(5))
    }

    func measureNow() {
        Task { await measure(window: nil) }
    }

    /// Other apps and websites can open yolvakti:// links too, so repeated requests are throttled.
    func measureFromLink() {
        guard Date.now.timeIntervalSince(lastFromLink) > 30 else { return }
        lastFromLink = .now
        measureNow()
    }

    // MARK: Scheduling

    private func reschedule(after delay: Duration = .zero) {
        loop?.cancel()
        loop = Task { [weak self] in
            try? await Task.sleep(for: delay)
            await self?.runLoop()
        }
    }

    /// Does no work outside the schedule; a single sleep waits for the next start.
    private func runLoop() async {
        while !Task.isCancelled {
            let now = Date.now
            guard settings.destination != nil, !settings.isPaused else { return setWatching(false) }

            guard let window = settings.window(containing: now) else {
                setWatching(false)
                guard let next = settings.nextStart(after: now) else { return }
                await sleep(until: next, tolerance: 5)
                continue
            }

            setWatching(true)
            let interval = TimeInterval(settings.intervalMinutes * 60)
            if let last = lastAutomatic, last <= now, now < last + interval {
                await sleep(until: min(last + interval, window.end), tolerance: 15)
                continue
            }
            lastAutomatic = now
            // Separate task: a measurement in flight completes even if a settings change restarts the loop.
            await Task { await self.measure(window: window) }.value
        }
    }

    private func sleep(until date: Date, tolerance: TimeInterval) async {
        try? await Task.sleep(for: .seconds(max(0.5, date.timeIntervalSinceNow)), tolerance: .seconds(tolerance), clock: .continuous)
    }

    /// App Nap is disabled only while monitoring; the Mac can still go to sleep.
    private func setWatching(_ watching: Bool) {
        if isWatching != watching { isWatching = watching }
        if watching, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching travel time")
        } else if !watching, let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
    }

    // MARK: Measuring

    /// A nil `window` means a manual measurement, which does not count toward the alert.
    private func measure(window: DateInterval?) async {
        guard let destination = settings.destination, !isMeasuring else { return }
        isMeasuring = true
        defer { isMeasuring = false }

        let chosenOrigin = settings.origin
        let origin: Coordinate
        do {
            if let chosenOrigin { origin = chosenOrigin.coordinate } else { origin = try await location.current() }
        } catch {
            problem = error.localizedDescription
            if let window { register(false, window: window) }
            return
        }

        // Google is off for now; the core module measures it too when given a key.
        let result = await TravelTime.measure(from: origin, to: destination.coordinate, googleKey: nil)
        // If the route changed while measuring, the result is stale; measure again.
        guard settings.destination == destination, settings.origin == chosenOrigin else { return measureNow() }

        let new = Snapshot(destinationName: destination.name, thresholdMinutes: settings.thresholdMinutes,
                           measuredAt: .now, apple: result.apple, google: result.google)
        problem = nil
        snapshot = new
        store.snapshot = new
        WidgetCenter.shared.reloadAllTimelines()

        guard let window else { return }
        let hasArrived = chosenOrigin == nil && origin.location.distance(from: destination.coordinate.location) < 500
        if register(new.meets(settings.rule) && !hasArrived, window: window) { notifier.send(new) }
    }

    @discardableResult
    private func register(_ meetsRule: Bool, window: DateInterval) -> Bool {
        var state = store.alertState
        let shouldNotify = state.register(meetsRule: meetsRule, windowStart: window.start)
        store.alertState = state
        return shouldNotify
    }

    func requestNotificationPermission() { notifier.requestPermission() }
}
