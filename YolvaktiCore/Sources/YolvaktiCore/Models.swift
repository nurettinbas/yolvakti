import Foundation

public struct Coordinate: Codable, Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct Destination: Codable, Equatable, Sendable {
    public var name: String
    public var address: String
    public var coordinate: Coordinate
    public init(name: String, address: String, coordinate: Coordinate) {
        self.name = name
        self.address = address
        self.coordinate = coordinate
    }
}

public enum AlertRule: String, Codable, CaseIterable, Sendable {
    /// Every source that returned a time must be at or below the threshold.
    case all
    /// One source at or below the threshold is enough.
    case any
}

public struct WatchSettings: Codable, Equatable, Sendable {
    /// nil means the current location.
    public var origin: Destination?
    public var destination: Destination?
    public var thresholdMinutes = 35
    /// Calendar.weekday values (1 = Sunday).
    public var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    public var startMinute = 17 * 60
    public var endMinute = 20 * 60
    public var intervalMinutes = 5
    public var rule = AlertRule.all
    public var isPaused = false
    public init() {}
}

/// A single reading from one source: either minutes or the reason it failed.
public struct Reading: Codable, Equatable, Sendable {
    public var minutes: Int?
    public var problem: String?

    public init(seconds: TimeInterval) { minutes = Int((seconds / 60).rounded()) }
    public init(problem: String) { self.problem = problem }
}

/// The latest state, written by the app and read by the widget.
public struct Snapshot: Codable, Equatable, Sendable {
    public var destinationName: String
    public var thresholdMinutes: Int
    public var measuredAt: Date
    public var apple: Reading
    /// nil when there is no Google key.
    public var google: Reading?

    public init(destinationName: String, thresholdMinutes: Int, measuredAt: Date, apple: Reading, google: Reading?) {
        self.destinationName = destinationName
        self.thresholdMinutes = thresholdMinutes
        self.measuredAt = measuredAt
        self.apple = apple
        self.google = google
    }

    public var availableMinutes: [Int] { [apple.minutes, google?.minutes].compactMap { $0 } }

    public func meets(_ rule: AlertRule) -> Bool {
        let values = availableMinutes
        guard !values.isEmpty else { return false }
        return switch rule {
        case .all: values.allSatisfy { $0 <= thresholdMinutes }
        case .any: values.contains { $0 <= thresholdMinutes }
        }
    }

    /// Time only for today, date and time for older readings.
    public func measuredText(relativeTo now: Date = .now) -> String {
        Calendar.current.isDate(measuredAt, inSameDayAs: now)
            ? measuredAt.formatted(date: .omitted, time: .shortened)
            : measuredAt.formatted(.dateTime.day().month(.abbreviated).hour().minute())
    }

    /// Short form; a range ("34–38") when sources differ.
    public var shortText: String? {
        guard let low = availableMinutes.min(), let high = availableMinutes.max() else { return nil }
        return low == high ? "\(low)" : "\(low)–\(high)"
    }
}
