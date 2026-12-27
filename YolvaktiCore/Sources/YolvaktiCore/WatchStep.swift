import CoreLocation
import Foundation

/// What the monitoring loop should do next.
public enum WatchStep: Equatable, Sendable {
    /// Nothing to watch until the settings change.
    case stop
    /// Outside the schedule; wait for the next window.
    case waitForWindow(start: Date)
    /// Inside a window, between two readings.
    case waitForReading(at: Date)
    case measure(window: DateInterval)
}

extension WatchSettings {
    public func nextStep(at now: Date, lastReading: Date?, calendar: Calendar = .current) -> WatchStep {
        guard destination != nil, !isPaused else { return .stop }
        guard let window = window(containing: now, calendar: calendar) else {
            return nextStart(after: now, calendar: calendar).map { .waitForWindow(start: $0) } ?? .stop
        }
        let interval = TimeInterval(intervalMinutes * 60)
        // A last reading in the future means the clock was moved back; measure again.
        if let lastReading, lastReading <= now, now < lastReading + interval {
            return .waitForReading(at: min(lastReading + interval, window.end))
        }
        return .measure(window: window)
    }

    /// Already at the destination, so there is no drive to announce. Only applies when measuring from the current location.
    public func hasArrived(at position: Coordinate) -> Bool {
        guard origin == nil, let destination else { return false }
        return position.location.distance(from: destination.coordinate.location) < 500
    }
}
