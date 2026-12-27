import Foundation
import Testing
@testable import YolvaktiCore

/// Every test gets its own empty defaults, removed afterwards.
private func withStore(_ body: (SharedStore, UserDefaults) throws -> Void) throws {
    let name = "yolvakti.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    try body(SharedStore(defaults: defaults), defaults)
}

@Suite struct StorageTests {
    @Test func startsEmpty() throws {
        try withStore { store, _ in
            #expect(store.settings == WatchSettings())
            #expect(store.snapshot == nil)
            #expect(store.alertState == AlertState())
        }
    }

    @Test func keepsWhatWasSaved() throws {
        try withStore { store, defaults in
            var settings = WatchSettings()
            settings.origin = Destination(name: "Work", address: "A", coordinate: Coordinate(latitude: 1, longitude: 2))
            settings.destination = Destination(name: "Home", address: "B", coordinate: Coordinate(latitude: 3, longitude: 4))
            settings.weekdays = [1, 7]
            settings.isPaused = true
            let reading = snapshot(34, nil)
            store.settings = settings
            store.snapshot = reading

            let reopened = SharedStore(defaults: defaults)
            #expect(reopened.settings == settings)
            #expect(reopened.snapshot == reading)
            store.snapshot = nil
            #expect(reopened.snapshot == nil)
        }
    }

    @Test func damagedDataFallsBackToDefaults() throws {
        try withStore { store, defaults in
            for key in ["settings", "snapshot", "alertState"] { defaults.set(Data("damaged".utf8), forKey: key) }
            #expect(store.settings == WatchSettings())
            #expect(store.snapshot == nil)
            #expect(store.alertState == AlertState())
        }
    }

    /// Quitting and reopening the app must not send the same alert twice.
    @Test func alertIsNotRepeatedAfterRestart() throws {
        try withStore { store, defaults in
            var state = store.alertState
            let first = [state.register(meetsRule: true, windowStart: at(28, 17)), state.register(meetsRule: true, windowStart: at(28, 17))]
            #expect(first == [false, true])
            store.alertState = state

            var restored = SharedStore(defaults: defaults).alertState
            let second = [restored.register(meetsRule: true, windowStart: at(28, 17)), restored.register(meetsRule: true, windowStart: at(28, 17))]
            #expect(second == [false, false])
        }
    }
}

@Suite struct SnapshotTests {
    @Test func secondsAreRoundedToMinutes() {
        #expect(Reading(seconds: 89).minutes == 1)
        #expect(Reading(seconds: 90).minutes == 2)
    }

    @Test func shortText() {
        #expect(snapshot(34, nil).shortText == "34")
        #expect(snapshot(34, 34).shortText == "34")
        #expect(snapshot(38, 34).shortText == "34–38")
        #expect(snapshot(nil, nil).shortText == nil)
    }

    @Test func olderReadingsShowTheDateToo() {
        let reading = snapshot(34, nil)
        let today = reading.measuredText(relativeTo: reading.measuredAt)
        #expect(today == reading.measuredAt.formatted(date: .omitted, time: .shortened))
        #expect(reading.measuredText(relativeTo: reading.measuredAt + 2 * 86_400).count > today.count)
    }

    @Test func brokenGoogleAnswersAreReported() {
        #expect(TravelTime.parseGoogle(data: Data(), status: 500).problem == "Google didn’t respond")
        #expect(TravelTime.parseGoogle(data: Data("<html>".utf8), status: 200).problem == "No route found")
        #expect(TravelTime.parseGoogle(data: Data(#"{"routes":[{"duration":"soon"}]}"#.utf8), status: 200).problem == "No route found")
    }
}
