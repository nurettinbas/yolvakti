import CoreLocation
import Foundation
import MapKit

public enum TravelTime {
    /// Queries the sources concurrently; one failing does not affect the other.
    public static func measure(from origin: Coordinate, to destination: Coordinate, googleKey: String?) async -> (apple: Reading, google: Reading?) {
        async let apple = apple(from: origin, to: destination)
        async let google = google(from: origin, to: destination, key: googleKey)
        return await (apple, google)
    }

    // MARK: Apple

    private struct DirectionsBox: @unchecked Sendable { let value: MKDirections }

    static func apple(from origin: Coordinate, to destination: Coordinate) async -> Reading {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: origin.location, address: nil)
        request.destination = MKMapItem(location: destination.location, address: nil)
        request.transportType = .automobile
        request.departureDate = .now
        let box = DirectionsBox(value: MKDirections(request: request))
        // MapKit has no configurable timeout, so cancel the request if there is no response.
        let timeout = Task {
            try await Task.sleep(for: .seconds(20))
            box.value.cancel()
        }
        defer { timeout.cancel() }
        do {
            // calculateETA skips the route geometry, so it is lighter than calculate().
            return Reading(seconds: try await box.value.calculateETA().expectedTravelTime)
        } catch {
            return Reading(problem: String(localized: "Couldn’t get travel time"))
        }
    }

    // MARK: Google

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    static func google(from origin: Coordinate, to destination: Coordinate, key: String?) async -> Reading? {
        guard let key, !key.isEmpty else { return nil }
        do {
            let (data, response) = try await session.data(for: googleRequest(from: origin, to: destination, key: key))
            return parseGoogle(data: data, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            return Reading(problem: String(localized: "Couldn’t connect"))
        }
    }

    static func googleRequest(from origin: Coordinate, to destination: Coordinate, key: String) throws -> URLRequest {
        struct Body: Encodable {
            struct Waypoint: Encodable {
                struct Location: Encodable { let latLng: Coordinate }
                let location: Location
                init(_ coordinate: Coordinate) { location = Location(latLng: coordinate) }
            }
            let origin: Waypoint
            let destination: Waypoint
            let travelMode = "DRIVE"
            let routingPreference = "TRAFFIC_AWARE"
        }
        var request = URLRequest(url: URL(string: "https://routes.googleapis.com/directions/v2:computeRoutes")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("routes.duration", forHTTPHeaderField: "X-Goog-FieldMask")
        request.httpBody = try JSONEncoder().encode(Body(origin: .init(origin), destination: .init(destination)))
        return request
    }

    static func parseGoogle(data: Data, status: Int) -> Reading {
        struct Response: Decodable {
            struct Route: Decodable { let duration: String? }
            let routes: [Route]?
        }
        switch status {
        case 200: break
        case 400, 401, 403: return Reading(problem: String(localized: "Key not accepted"))
        case 429: return Reading(problem: String(localized: "Quota reached"))
        default: return Reading(problem: String(localized: "Google didn’t respond"))
        }
        guard let text = try? JSONDecoder().decode(Response.self, from: data).routes?.first?.duration,
              text.hasSuffix("s"), let seconds = Double(text.dropLast())
        else { return Reading(problem: String(localized: "No route found")) }
        return Reading(seconds: seconds)
    }
}

extension Coordinate {
    public var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
    public init(_ location: CLLocation) {
        self.init(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }
}
