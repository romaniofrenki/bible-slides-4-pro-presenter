import Foundation
import OnlineSources
import TestSupport

/// A clock the test moves by hand.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time = Date(timeIntervalSinceReferenceDate: 0)
    var now: Date { lock.withLock { time } }
    func advance(_ seconds: TimeInterval) { lock.withLock { time += seconds } }
}

/// A sleep that doesn't wait: it records how long it was asked to sleep, then runs `then` (a test
/// changes an answer between two tries with it).
final class Sleeps: @unchecked Sendable {
    private let lock = NSLock()
    private var asked: [Duration] = []
    private var action: (@Sendable () -> Void)?

    var taken: [Duration] { lock.withLock { asked } }

    func then(_ action: @escaping @Sendable () -> Void) {
        lock.withLock { self.action = action }
    }

    func sleep(_ duration: Duration) async throws {
        let action = lock.withLock {
            asked.append(duration)
            return self.action
        }
        action?()
    }
}

/// A memory key store that counts its reads: the library reads the key once at the start of each
/// call, so a test waits on `reads` until that many calls have started.
final class CountedKeys: KeyStore, @unchecked Sendable {
    private let keys: MemoryKeyStore
    let reads = Tally()

    init(_ keys: [String: String]) {
        self.keys = MemoryKeyStore(keys)
    }

    func key(for service: OnlineService) -> String? {
        defer { reads.add() }
        return keys.key(for: service)
    }

    func setKey(_ key: String?, for service: OnlineService) {
        keys.setKey(key, for: service)
    }
}
