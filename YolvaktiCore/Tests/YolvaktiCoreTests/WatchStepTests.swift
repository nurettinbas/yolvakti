import Foundation
import Testing
@testable import YolvaktiCore

private let kadikoy = Coordinate(latitude: 40.9903, longitude: 29.029)

/// Weekdays 17:00–20:00, every 5 minutes.
private func watching(_ change: (inout WatchSettings) -> Void = { _ in }) -> WatchSettings {
    var settings = WatchSettings()
    settings.destination = Destination(name: "Home", address: "", coordinate: kadikoy)
    change(&settings)
    return settings
}

@Suite struct WatchStepTests {
    private let evening = DateInterval(start: at(28, 17), end: at(28, 20))

    @Test func stopsWithoutDestinationWhenPausedOrWithoutDays() {
        #expect(WatchSettings().nextStep(at: at(28, 18), lastReading: nil, calendar: calendar) == .stop)
        #expect(watching { $0.isPaused = true }.nextStep(at: at(28, 18), lastReading: nil, calendar: calendar) == .stop)
        #expect(watching { $0.weekdays = [] }.nextStep(at: at(28, 18), lastReading: nil, calendar: calendar) == .stop)
    }

    @Test func waitsForTheNextWindow() {
        #expect(watching().nextStep(at: at(28, 9), lastReading: nil, calendar: calendar) == .waitForWindow(start: at(28, 17)))
        #expect(watching().nextStep(at: at(28, 20), lastReading: at(28, 19, 59), calendar: calendar) == .waitForWindow(start: at(29, 17)))
    }

    @Test func measuresAtOnceThenKeepsTheInterval() {
        let settings = watching()
        #expect(settings.nextStep(at: at(28, 17), lastReading: nil, calendar: calendar) == .measure(window: evening))
        #expect(settings.nextStep(at: at(28, 17, 4), lastReading: at(28, 17), calendar: calendar) == .waitForReading(at: at(28, 17, 5)))
        #expect(settings.nextStep(at: at(28, 17, 5), lastReading: at(28, 17), calendar: calendar) == .measure(window: evening))
    }

    @Test func neverWaitsPastTheEndOfTheWindow() {
        let step = watching { $0.intervalMinutes = 15 }.nextStep(at: at(28, 19, 56), lastReading: at(28, 19, 55), calendar: calendar)
        #expect(step == .waitForReading(at: at(28, 20)))
    }

    @Test func measuresAgainWhenTheClockMovesBack() {
        #expect(watching().nextStep(at: at(28, 18), lastReading: at(28, 19), calendar: calendar) == .measure(window: evening))
    }

    /// Walks a whole week the way the app does.
    @Test func aWeekHasTheExpectedNumberOfReadings() {
        let settings = watching()
        var now = at(28, 0), last: Date?, readings = 0, steps = 0
        let end = now + 7 * 86_400
        while now < end, steps < 10_000 {
            steps += 1
            switch settings.nextStep(at: now, lastReading: last, calendar: calendar) {
            case .stop: Issue.record("Stopped unexpectedly"); return
            case .waitForWindow(let date), .waitForReading(let date):
                guard date > now else { Issue.record("Waiting for a past date"); return }
                now = date
            case .measure:
                readings += 1
                last = now
            }
        }
        #expect(readings == 5 * 36) // 5 days, 3 hours, every 5 minutes
    }

    @Test func arrivalOnlyCountsFromTheCurrentLocation() {
        let near = Coordinate(latitude: 40.9925, longitude: 29.029), far = Coordinate(latitude: 41.0369, longitude: 28.985)
        #expect(watching().hasArrived(at: near))
        #expect(!watching().hasArrived(at: far))
        #expect(!watching { $0.origin = Destination(name: "Work", address: "", coordinate: near) }.hasArrived(at: near))
        #expect(!WatchSettings().hasArrived(at: near))
    }
}

@Suite struct ScheduleEdgeTests {
    @Test func sameStartAndEndMeansAllDay() {
        let settings = watching { $0.startMinute = 480; $0.endMinute = 480 }
        #expect(settings.window(containing: at(28, 12), calendar: calendar) == DateInterval(start: at(28, 8), end: at(29, 8)))
    }

    /// Clocks go forward on 2027-03-28 and back on 2026-10-25 in Berlin.
    @Test func daylightSavingChanges() throws {
        var berlin = Calendar(identifier: .gregorian)
        berlin.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) throws -> Date {
            try #require(berlin.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
        }
        let everyDay: Set<Int> = [1, 2, 3, 4, 5, 6, 7]

        // 02:30 does not exist that night; the window must still open.
        let early = watching { $0.weekdays = everyDay; $0.startMinute = 150; $0.endMinute = 300 }
        #expect(early.window(containing: try date(2027, 3, 28, 4), calendar: berlin)?.end == (try date(2027, 3, 28, 5)))

        // One hour is repeated, so a 7-hour night lasts 8.
        let night = watching { $0.weekdays = everyDay; $0.startMinute = 23 * 60; $0.endMinute = 6 * 60 }
        #expect(night.window(containing: try date(2026, 10, 25, 5), calendar: berlin)?.duration == 8 * 3600)
    }
}
