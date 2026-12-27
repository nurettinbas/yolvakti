import Foundation

/// Storage shared by the app and the widget. Never put API keys here.
public struct SharedStore {
    /// Written to Info.plist from Signing.xcconfig. Empty without a team signature, in which case data stays in the app.
    public static let groupID = (Bundle.main.object(forInfoDictionaryKey: "YolvaktiGroupID") as? String).flatMap { $0.isEmpty ? nil : $0 }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? Self.groupID.flatMap { UserDefaults(suiteName: $0) } ?? .standard
    }

    public var settings: WatchSettings {
        get { read("settings") ?? WatchSettings() }
        nonmutating set { write(newValue, "settings") }
    }

    public var snapshot: Snapshot? {
        get { read("snapshot") }
        nonmutating set { write(newValue, "snapshot") }
    }

    public var alertState: AlertState {
        get { read("alertState") ?? AlertState() }
        nonmutating set { write(newValue, "alertState") }
    }

    private func read<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write<T: Encodable>(_ value: T?, _ key: String) {
        defaults.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}
