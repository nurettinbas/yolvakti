import Foundation

/// Art arda iki uygun ölçümde, izleme aralığı başına bir kez uyarır.
public struct AlertState: Codable, Equatable, Sendable {
    public static let requiredStreak = 2
    private var windowStart: Date?
    private var streak = 0
    private var hasNotified = false

    public init() {}

    /// Bildirim gönderilmesi gerekiyorsa true döner.
    public mutating func register(meetsRule: Bool, windowStart: Date) -> Bool {
        if self.windowStart != windowStart {
            self = AlertState()
            self.windowStart = windowStart
        }
        streak = meetsRule ? streak + 1 : 0
        guard streak >= Self.requiredStreak, !hasNotified else { return false }
        hasNotified = true
        return true
    }
}
