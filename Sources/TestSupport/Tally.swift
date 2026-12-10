import Foundation

/// A count shared across tasks: it goes up and down, remembers its highest, and lets a test wait
/// until it reaches a number, instead of sleeping and hoping.
public final class Tally: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    private var most = 0
    private var waiting: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []

    public init() {}

    /// The count now.
    public var value: Int { lock.withLock { count } }

    /// The highest the count has been.
    public var highest: Int { lock.withLock { most } }

    /// Adds `amount` (negative to take away), then wakes every wait the count has reached.
    public func add(_ amount: Int = 1) {
        let reached = lock.withLock {
            count += amount
            most = max(most, count)
            let reached = waiting.filter { count >= $0.count }
            waiting.removeAll { count >= $0.count }
            return reached
        }
        reached.forEach { $0.continuation.resume() }
    }

    /// Returns once the count is `count` or more.
    public func until(_ count: Int) async {
        await withCheckedContinuation { continuation in
            let reached = lock.withLock {
                if self.count >= count { return true }
                waiting.append((count, continuation))
                return false
            }
            if reached { continuation.resume() }
        }
    }
}
