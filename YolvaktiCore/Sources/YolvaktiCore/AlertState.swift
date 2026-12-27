import Foundation

/// Alerts once per monitoring window, after two qualifying readings in a row.
public struct AlertState: Codable, Equatable, Sendable {
    public static let requiredStreak = 2
    private var windowStart: Date?
    private var streak = 0
    private var hasNotified = false

    public init() {}

    /// Returns true when a notification should be sent.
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
