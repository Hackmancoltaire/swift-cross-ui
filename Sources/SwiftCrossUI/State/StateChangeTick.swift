import Mutex

/// Records when a state property last changed, measured in ticks of a global
/// state change counter.
///
/// View graph nodes compare this against the tick at which they last computed
/// their layout, so that they can skip updates for changes that a more recent
/// layout pass has already taken into account (for example, when an ancestor
/// updated in the meantime).
final class StateChangeTick: Sendable {
    /// The number of state changes recorded so far.
    private static let counter = Mutex<UInt64>(0)

    /// The tick of the most recently recorded state change. A layout pass that
    /// starts now observes every change up to and including this tick.
    static var current: UInt64 {
        counter.withLock { $0 }
    }

    /// The tick of the latest change recorded by this instance.
    private let latest = Mutex<UInt64>(0)

    /// The tick of the latest change recorded by this instance, or 0 if no
    /// change has been recorded.
    var value: UInt64 {
        latest.withLock { $0 }
    }

    /// Records a change. Can be called from any thread.
    func recordChange() {
        latest.withLock { latest in
            latest = Self.counter.withLock { counter in
                counter += 1
                return counter
            }
        }
    }
}
