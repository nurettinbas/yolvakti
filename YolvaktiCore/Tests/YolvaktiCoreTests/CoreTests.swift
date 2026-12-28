import Foundation
import Testing
@testable import YolvaktiCore

let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
    return calendar
}()

/// 2026-12-28 is a Monday.
func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

func snapshot(_ apple: Int?, _ google: Int?) -> Snapshot {
    func reading(_ minutes: Int?) -> Reading { minutes.map { Reading(seconds: Double($0 * 60)) } ?? Reading(problem: "x") }
    return Snapshot(destinationName: "Home", thresholdMinutes: 35, measuredAt: .now, apple: reading(apple), google: reading(google))
}

@Suite struct ScheduleTests {
    @Test func windowBoundaries() {
        let settings = WatchSettings()
        #expect(settings.window(containing: at(28, 16, 59), calendar: calendar) == nil)
        #expect(settings.window(containing: at(28, 17), calendar: calendar)?.end == at(28, 20))
        #expect(settings.window(containing: at(28, 20), calendar: calendar) == nil)
        #expect(settings.window(containing: at(27, 18), calendar: calendar) == nil) // Sunday
    }

    @Test func nextStartSkipsWeekend() {
        let settings = WatchSettings()
        #expect(settings.nextStart(after: at(25, 18), calendar: calendar) == at(28, 17))
        #expect(settings.nextStart(after: at(28, 9), calendar: calendar) == at(28, 17))
    }

    @Test func nextStartSameWeekdayNextWeekAndEmpty() {
        var settings = WatchSettings()
        settings.weekdays = [2]
        #expect(settings.nextStart(after: at(21, 18), calendar: calendar) == at(28, 17))
        settings.weekdays = []
        #expect(settings.nextStart(after: at(28, 9), calendar: calendar) == nil)
    }

    @Test func overnightWindow() {
        var settings = WatchSettings()
        settings.weekdays = [2]
        settings.startMinute = 23 * 60
        settings.endMinute = 60
        #expect(settings.window(containing: at(29, 0, 30), calendar: calendar)?.start == at(28, 23))
        #expect(settings.window(containing: at(28, 0, 30), calendar: calendar) == nil)
    }
}

/// Settings saved before the origin picker existed must still load.
@Test func settingsSavedWithoutOriginStillLoad() throws {
    var settings = WatchSettings()
    settings.thresholdMinutes = 50
    let data = try JSONEncoder().encode(settings)
    #expect(!String(decoding: data, as: UTF8.self).contains("origin"))
    #expect(try JSONDecoder().decode(WatchSettings.self, from: data) == settings)
}

@Suite struct AlertTests {
    @Test func rules() {
        #expect(snapshot(34, 34).meets(.all))
        #expect(snapshot(34, 35).meets(.all)) // equal to the threshold counts
        #expect(!snapshot(34, 36).meets(.all))
        #expect(snapshot(34, 40).meets(.any))
        #expect(snapshot(35, 40).meets(.any))
        #expect(!snapshot(36, 40).meets(.any))
        #expect(snapshot(34, nil).meets(.all)) // a failing source does not block
        #expect(!snapshot(nil, nil).meets(.any))
    }

    @Test func notifiesOncePerWindowAfterTwoInARow() {
        var state = AlertState()
        let results = [true, false, true, true, true, false, true, true].map {
            state.register(meetsRule: $0, windowStart: at(28, 17))
        }
        #expect(results == [false, false, false, true, false, false, false, false])
        let nextDay = [true, true].map { state.register(meetsRule: $0, windowStart: at(29, 17)) }
        #expect(nextDay == [false, true])
    }
}

@Suite struct GoogleTests {
    @Test func parsing() {
        #expect(TravelTime.parseGoogle(data: Data(#"{"routes":[{"duration":"2040s"}]}"#.utf8), status: 200).minutes == 34)
        #expect(TravelTime.parseGoogle(data: Data("{}".utf8), status: 200).problem == "No route found")
        #expect(TravelTime.parseGoogle(data: Data(), status: 403).problem == "Key not accepted")
        #expect(TravelTime.parseGoogle(data: Data(), status: 429).problem == "Quota reached")
    }

    @Test func requestKeepsKeyAndLocationOutOfURL() throws {
        let point = Coordinate(latitude: 41.0369, longitude: 28.985)
        let request = try TravelTime.googleRequest(from: point, to: point, key: "test")
        #expect(request.url?.query == nil)
        #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == "test")
        #expect(String(decoding: request.httpBody!, as: UTF8.self).contains(#""latLng":{"#))
    }

    @Test func noKeyMeansNoRequest() async {
        let point = Coordinate(latitude: 0, longitude: 0)
        #expect(await TravelTime.google(from: point, to: point, key: nil) == nil)
    }
}

/// Queries the real Apple service: Taksim → Kadıköy.
@Test(.enabled(if: ProcessInfo.processInfo.environment["YOLVAKTI_LIVE"] == "1"))
func liveApple() async {
    let reading = await TravelTime.apple(from: .init(latitude: 41.0369, longitude: 28.985), to: .init(latitude: 40.9903, longitude: 29.029))
    print("LIVE APPLE:", reading)
    #expect((reading.minutes ?? 0) > 0)
}
