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
        return String(localized: "\(text) dk")
    }

    var statusText: String {
        if settings.destination == nil { return String(localized: "Hedefinizi seçerek başlayın") }
        if settings.isPaused { return String(localized: "İzleme duraklatıldı") }
        if let window = settings.window(containing: .now) {
            return String(localized: "\(window.end.formatted(date: .omitted, time: .shortened)) saatine kadar izleniyor")
        }
        guard let next = settings.nextStart(after: .now) else { return String(localized: "İzleme günü seçilmedi") }
        return String(localized: "Sonraki izleme: \(next.formatted(.dateTime.weekday(.wide).hour().minute()))")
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
        // Uyanınca ağın gelmesi için kısa bir pay bırakılır.
        reschedule(after: .seconds(5))
    }

    func measureNow() {
        Task { await measure(window: nil) }
    }

    /// yolvakti:// bağlantısını başka uygulama ve siteler de açabilir; art arda ölçüm başlatamasınlar.
    func measureFromLink() {
        guard Date.now.timeIntervalSince(lastFromLink) > 30 else { return }
        lastFromLink = .now
        measureNow()
    }

    // MARK: Zamanlama

    private func reschedule(after delay: Duration = .zero) {
        loop?.cancel()
        loop = Task { [weak self] in
            try? await Task.sleep(for: delay)
            await self?.runLoop()
        }
    }

    /// Aralık dışında hiçbir iş yapmaz; tek bir uyku sonraki başlangıcı bekler.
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
            // Ayrı görev: ayar değişip döngü yenilense de başlamış ölçüm tamamlanır.
            await Task { await self.measure(window: window) }.value
        }
    }

    private func sleep(until date: Date, tolerance: TimeInterval) async {
        try? await Task.sleep(for: .seconds(max(0.5, date.timeIntervalSinceNow)), tolerance: .seconds(tolerance), clock: .continuous)
    }

    /// App Nap yalnızca izleme sürerken kapatılır; Mac'in uykuya geçmesi engellenmez.
    private func setWatching(_ watching: Bool) {
        if isWatching != watching { isWatching = watching }
        if watching, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Yol süresi izleniyor")
        } else if !watching, let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
    }

    // MARK: Ölçüm

    /// `window` nil ise elle ölçümdür ve uyarı sayacına katılmaz.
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

        // Google şimdilik kapalı; ortak modül anahtar verilirse onu da ölçer.
        let result = await TravelTime.measure(from: origin, to: destination.coordinate, googleKey: nil)
        // Ölçüm sürerken güzergâh değiştiyse sonuç geçersizdir; yenisi ölçülür.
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
