import Foundation

/// The keys the app is built with (SRC-13): `Scripts/make-app.sh` writes them, scrambled, into the
/// app's resources as `online-keys.bin`; this store reads that file from the bundle it is given,
/// once, when made. No file, or a file that isn't whole, gives no key at all. The scrambling only
/// keeps a key from being read straight off the app's files: anyone with the app can undo it.
///
/// The file: the four bytes `BSK1`, then one entry per service until the end, each
///
///     id length   1 byte
///     id          the service's ID, UTF-8, as it is
///     key length  2 bytes, big-endian
///     pad         key length random bytes
///     key         key length bytes: the key's UTF-8, each byte XORed with the pad's
public struct BuiltInKeyStore: KeyStore {
    /// The file's name in the app's resources.
    public static let fileName = "online-keys.bin"
    private static let magic = Data("BSK1".utf8)

    /// The keys by service ID.
    private let keys: [String: String]

    public init(bundle: Bundle) {
        let file = bundle.resourceURL?.appendingPathComponent(Self.fileName)
        keys = file.flatMap { try? Data(contentsOf: $0) }.flatMap(Self.unscrambled) ?? [:]
    }

    public func key(for service: OnlineService) -> String? {
        keys[service.id]
    }

    /// The file's bytes for `keys` (by service ID), each key XORed with a pad of fresh random bytes;
    /// an empty key is left out.
    public static func scrambled(_ keys: [String: String]) -> Data {
        var data = magic
        for (id, key) in keys.sorted(by: { $0.key < $1.key }) where !key.isEmpty {
            let idBytes = Data(id.utf8)
            let keyBytes = Data(key.utf8)
            precondition(idBytes.count <= UInt8.max && keyBytes.count <= UInt16.max, "a service ID or key too long")
            let pad = Data((0..<keyBytes.count).map { _ in UInt8.random(in: 0...UInt8.max) })
            data.append(UInt8(idBytes.count))
            data.append(idBytes)
            data.append(UInt8(keyBytes.count >> 8))
            data.append(UInt8(keyBytes.count & 0xFF))
            data.append(pad)
            data.append(Data(zip(keyBytes, pad).map { $0 ^ $1 }))
        }
        return data
    }

    /// The keys a whole file holds; nil for anything else.
    private static func unscrambled(_ data: Data) -> [String: String]? {
        var bytes = [UInt8](data)[...]
        guard bytes.starts(with: magic) else { return nil }
        bytes = bytes.dropFirst(magic.count)
        func take(_ count: Int) -> ArraySlice<UInt8>? {
            guard bytes.count >= count else { return nil }
            defer { bytes = bytes.dropFirst(count) }
            return bytes.prefix(count)
        }
        var keys: [String: String] = [:]
        while !bytes.isEmpty {
            guard let idLength = take(1)?.first, let idBytes = take(Int(idLength)),
                  let id = String(bytes: idBytes, encoding: .utf8),
                  let length = take(2).map({ Int($0.first!) << 8 | Int($0.last!) }),
                  let pad = take(length), let scrambled = take(length),
                  let key = String(bytes: zip(scrambled, pad).map { $0 ^ $1 }, encoding: .utf8)
            else { return nil }
            if !key.isEmpty { keys[id] = key }
        }
        return keys
    }
}
