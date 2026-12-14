import Foundation
import Security

/// Where a service's API key is read from. The library reads it on every call, so a new key works
/// at once. A key is never logged, printed, put in a sentence or in a URL, or written to a file of
/// the app's.
public protocol KeyStore: Sendable {
    /// The service's key, nil when there's none.
    func key(for service: OnlineService) -> String?
}

/// A store the app can change: the Translations sheet saves and removes a key through it.
public protocol WritableKeyStore: KeyStore {
    /// Saves the service's key, replacing the one before; nil or empty deletes it. Returns whether
    /// the store did it: when it didn't, the key before stays.
    @discardableResult
    func setKey(_ key: String?, for service: OnlineService) -> Bool
}

/// The app's store: a generic password in the login Keychain, service `Bible Slides`, account the
/// service's ID. No test touches it; it is checked by hand at the app gate.
public struct KeychainKeyStore: WritableKeyStore {
    private static let keychainService = "Bible Slides"

    public init() {}

    public func key(for service: OnlineService) -> String? {
        var query = Self.query(for: service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
              let key = String(data: data, encoding: .utf8), !key.isEmpty
        else { return nil }
        return key
    }

    /// Saves the service's key, replacing the one before; nil or empty deletes it. Returns whether
    /// the Keychain did it.
    @discardableResult
    public func setKey(_ key: String?, for service: OnlineService) -> Bool {
        let query = Self.query(for: service)
        guard let key, !key.isEmpty else {
            let deleted = SecItemDelete(query as CFDictionary)
            return deleted == errSecSuccess || deleted == errSecItemNotFound
        }
        let data = Data(key.utf8)
        // Update in place, so a failed save leaves the old key; add only when there is none.
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updated != errSecItemNotFound { return updated == errSecSuccess }
        var item = query
        item[kSecValueData as String] = data
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private static func query(for service: OnlineService) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: service.id,
        ]
    }
}

/// The command line's store and the live tests': `<ID>_API_KEY`, else `<ID>_API`
/// (`YOUVERSION_API_KEY`, `YOUVERSION_API`), from the environment it is given, not the process's.
/// An empty variable is none.
public struct EnvironmentKeyStore: KeyStore {
    private let environment: [String: String]

    public init(environment: [String: String]) {
        self.environment = environment
    }

    /// The variables read for `service`, in the order they are tried: the first is the one to tell a
    /// user to set.
    public static func variables(for service: OnlineService) -> [String] {
        let prefix = service.id.uppercased()
        return ["\(prefix)_API_KEY", "\(prefix)_API"]
    }

    public func key(for service: OnlineService) -> String? {
        Self.variables(for: service).lazy.compactMap { environment[$0] }.first { !$0.isEmpty }
    }
}

/// The tests' store and the screenshot walk's: keys by service ID, changeable while a library
/// reads them.
public final class MemoryKeyStore: WritableKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var keys: [String: String]
    private var refuses = false

    /// `keys`: by service ID.
    public init(_ keys: [String: String] = [:]) {
        self.keys = keys
    }

    public func key(for service: OnlineService) -> String? {
        lock.withLock { keys[service.id] }
    }

    /// Every change is refused from now on, as the Keychain may refuse one.
    public var refusesChanges: Bool {
        get { lock.withLock { refuses } }
        set { lock.withLock { refuses = newValue } }
    }

    /// Replaces the service's key; nil or empty deletes it. False, changing nothing, while it
    /// `refusesChanges`.
    @discardableResult
    public func setKey(_ key: String?, for service: OnlineService) -> Bool {
        lock.withLock {
            guard !refuses else { return false }
            keys[service.id] = key.flatMap { $0.isEmpty ? nil : $0 }
            return true
        }
    }
}

/// Whose key a `LayeredKeyStore` gives.
public enum KeyOrigin: Equatable, Sendable {
    /// The one the user typed.
    case typed
    /// The one the app was built with.
    case builtIn
}

/// The app's store (SRC-13): the key the user typed (the Keychain's), else the one the app was
/// built with. Saving and removing change the typed key only, so removing it brings the built-in
/// one back.
public struct LayeredKeyStore: WritableKeyStore {
    /// Where the typed key is saved and removed.
    public let typed: any WritableKeyStore
    /// The key used while none is typed.
    public let builtIn: any KeyStore

    public init(typed: any WritableKeyStore, builtIn: any KeyStore) {
        self.typed = typed
        self.builtIn = builtIn
    }

    public func key(for service: OnlineService) -> String? {
        typed.key(for: service) ?? builtIn.key(for: service)
    }

    /// Whose key `key(for:)` gives; nil when there's none.
    public func origin(for service: OnlineService) -> KeyOrigin? {
        if typed.key(for: service) != nil { return .typed }
        return hasBuiltInKey(for: service) ? .builtIn : nil
    }

    /// The app was built with a key for the service, whether or not one is typed.
    public func hasBuiltInKey(for service: OnlineService) -> Bool {
        builtIn.key(for: service) != nil
    }

    /// Saves or (nil or empty) removes the typed key; the built-in one is never changed.
    @discardableResult
    public func setKey(_ key: String?, for service: OnlineService) -> Bool {
        typed.setKey(key, for: service)
    }
}
