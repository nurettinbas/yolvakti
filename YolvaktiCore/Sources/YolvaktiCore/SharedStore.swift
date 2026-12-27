import Foundation

/// Uygulama ile widget'ın ortak alanı. Google anahtarı burada değil, Anahtar Zinciri'ndedir.
public struct SharedStore {
    /// Signing.xcconfig'ten Info.plist'e yazılır. Ekip imzası yoksa boştur; o zaman veri yalnız uygulamada kalır.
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
