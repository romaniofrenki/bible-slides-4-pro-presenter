import Foundation

/// Where the settings are remembered: a key-value store. The app uses `UserDefaults`; the
/// screenshot walk and the tests use `MemorySettings`, so they never touch the user's preferences.
public protocol SettingsStore: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: SettingsStore {}

/// Settings kept in memory only, for as long as the store lives.
public final class MemorySettings: SettingsStore {
    /// What was stored, by key.
    public private(set) var values: [String: Any] = [:]

    public init() {}

    public func object(forKey key: String) -> Any? { values[key] }
    public func set(_ value: Any?, forKey key: String) { values[key] = value }
}
