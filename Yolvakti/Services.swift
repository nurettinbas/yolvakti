import CoreLocation
import Foundation
import UserNotifications
import YolvaktiCore

// MARK: Konum

struct LocationProblem: LocalizedError {
    let errorDescription: String?
}

/// Konumu sürekli izlemez; her ölçümde bir kez, 100 metre hassasiyetle ister.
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
            throw LocationProblem(errorDescription: String(localized: "Konum izni bekleniyor"))
        case .denied, .restricted:
            throw LocationProblem(errorDescription: String(localized: "Konum izni kapalı. Sistem Ayarları › Gizlilik ve Güvenlik › Konum Servisleri bölümünden açabilirsiniz."))
        default: break
        }
        if let recent = recentLocation(within: 60) { return recent }
        guard waiting == nil else { throw LocationProblem(errorDescription: String(localized: "Konum zaten alınıyor")) }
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
            finish(.failure(LocationProblem(errorDescription: String(localized: "Konum alınamadı"))))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != status else { return }
        status = manager.authorizationStatus
        onAuthorizationChange?()
    }
}

// MARK: Bildirim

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
        content.title = String(localized: "Yola çıkmak için uygun bir an")
        var parts: [String] = []
        if let minutes = snapshot.apple.minutes { parts.append("Apple " + String(localized: "\(minutes) dk")) }
        if let minutes = snapshot.google?.minutes { parts.append("Google " + String(localized: "\(minutes) dk")) }
        content.body = "\(snapshot.destinationName): \(parts.joined(separator: " · "))"
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "uygun-an", content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
