import Foundation

extension WatchSettings {
    /// The monitoring window containing the given date. If the end is before the start, it runs into the next day.
    public func window(containing date: Date, calendar: Calendar = .current) -> DateInterval? {
        for offset in [0, -1] {
            if let window = window(dayOffset: offset, from: date, calendar: calendar),
               window.start <= date, date < window.end { return window }
        }
        return nil
    }

    public func nextStart(after date: Date, calendar: Calendar = .current) -> Date? {
        for offset in 0...7 {
            if let window = window(dayOffset: offset, from: date, calendar: calendar), window.start > date {
                return window.start
            }
        }
        return nil
    }

    private func window(dayOffset: Int, from date: Date, calendar: Calendar) -> DateInterval? {
        guard let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: date)),
              weekdays.contains(calendar.component(.weekday, from: day)),
              let endDay = calendar.date(byAdding: .day, value: endMinute <= startMinute ? 1 : 0, to: day),
              let start = calendar.date(bySettingHour: startMinute / 60, minute: startMinute % 60, second: 0, of: day),
              let end = calendar.date(bySettingHour: endMinute / 60, minute: endMinute % 60, second: 0, of: endDay),
              start < end
        else { return nil }
        return DateInterval(start: start, end: end)
    }
}
