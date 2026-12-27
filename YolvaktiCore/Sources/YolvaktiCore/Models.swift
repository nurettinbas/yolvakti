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
    /// Süre veren bütün kaynaklar eşiğin altında olmalı.
    case all
    /// Kaynaklardan birinin eşiğin altında olması yeterli.
    case any
}

public struct WatchSettings: Codable, Equatable, Sendable {
    /// nil ise bulunulan konum kullanılır.
    public var origin: Destination?
    public var destination: Destination?
    public var thresholdMinutes = 35
    /// Calendar.weekday değerleri (1 = Pazar).
    public var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    public var startMinute = 17 * 60
    public var endMinute = 20 * 60
    public var intervalMinutes = 5
    public var rule = AlertRule.all
    public var isPaused = false
    public init() {}
}

/// Bir kaynağın tek ölçümü: ya dakika ya da hata nedeni.
public struct Reading: Codable, Equatable, Sendable {
    public var minutes: Int?
    public var problem: String?

    public init(seconds: TimeInterval) { minutes = Int((seconds / 60).rounded()) }
    public init(problem: String) { self.problem = problem }
}

/// Uygulamanın yazdığı, widget'ın okuduğu son durum.
public struct Snapshot: Codable, Equatable, Sendable {
    public var destinationName: String
    public var thresholdMinutes: Int
    public var measuredAt: Date
    public var apple: Reading
    /// Google anahtarı girilmemişse nil.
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
        case .all: values.allSatisfy { $0 < thresholdMinutes }
        case .any: values.contains { $0 < thresholdMinutes }
        }
    }

    /// Bugünkü ölçümde saat, eskilerde tarih ve saat.
    public func measuredText(relativeTo now: Date = .now) -> String {
        Calendar.current.isDate(measuredAt, inSameDayAs: now)
            ? measuredAt.formatted(date: .omitted, time: .shortened)
            : measuredAt.formatted(.dateTime.day().month(.abbreviated).hour().minute())
    }

    /// Kısa gösterim: kaynaklar farklıysa aralık ("34–38").
    public var shortText: String? {
        guard let low = availableMinutes.min(), let high = availableMinutes.max() else { return nil }
        return low == high ? "\(low)" : "\(low)–\(high)"
    }
}
