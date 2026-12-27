import CoreLocation
import Foundation
import UserNotifications
import YolvaktiCore

// MARK: Location

struct LocationProblem: LocalizedError {
    let errorDescription: String?
}

/// Never tracks continuously; asks once per measurement with 100 m accuracy.
final class LocationService: NSObject, CLLocationManagerDelegate {
    var onAuthorizationChange: (() -> Void)?
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<Coordinate, any Error>?
    private var status: CLAuthorizationStatus

    override init() {
        status = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func current() async throws -> Coordinate {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
            throw LocationProblem(errorDescription: String(localized: "Waiting for location permission"))
        case .denied, .restricted:
            throw LocationProblem(errorDescription: String(localized: "Location access is off. You can turn it on in System Settings › Privacy & Security › Location Services."))
        default: break
        }
        if let recent = recentLocation(within: 60) { return recent }
        guard waiting == nil else { throw LocationProblem(errorDescription: String(localized: "Already getting your location")) }
        return try await withCheckedThrowingContinuation {
            waiting = $0
            manager.requestLocation()
        }
    }

    private func recentLocation(within seconds: TimeInterval) -> Coordinate? {
        guard let location = manager.location, -location.timestamp.timeIntervalSinceNow < seconds else { return nil }
        return Coordinate(location)
    }

    private func finish(_ result: Result<Coordinate, any Error>) {
        waiting?.resume(with: result)
        waiting = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last { finish(.success(Coordinate(location))) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        if let recent = recentLocation(within: 600) {
            finish(.success(recent))
        } else {
            finish(.failure(LocationProblem(errorDescription: String(localized: "Couldn’t get your location"))))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != status else { return }
        status = manager.authorizationStatus
        onAuthorizationChange?()
    }
}

// MARK: Notification

final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermission() {
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
    }

    func send(_ snapshot: Snapshot) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "A good moment to leave")
        var parts: [String] = []
        if let minutes = snapshot.apple.minutes { parts.append("Apple " + String(localized: "\(minutes) min")) }
        if let minutes = snapshot.google?.minutes { parts.append("Google " + String(localized: "\(minutes) min")) }
        content.body = "\(snapshot.destinationName): \(parts.joined(separator: " · "))"
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "good-moment", content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
