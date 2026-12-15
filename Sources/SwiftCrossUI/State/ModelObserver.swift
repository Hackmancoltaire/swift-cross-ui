import Foundation
import Mutex
import ObservationPolyfillCore

/// This protocol can be adopted by classes responsible for handling part of the stateful hierarchy. It makes
/// it easy to automatically update the view when observable models change.
///
/// The most important rule: Every computation of a `body` property MUST be performed inside a call to
/// ``observe(with:_:)``. For example:
///
///     let body = self.observe(in: backend) { view.body }
///     // Use `body`
///
/// Then, ``viewModelDidChange(backend:)`` will automatically be called the next time a view
/// model conforming to `Observable` and used inside the `body` computation changes.
///
/// - Important: `self` MUST only be used to observe a single view because
/// ``viewModelDidChange(backend:)`` will only be called for the most recent call to
/// ``observe(with:_:)`` in order to prevent duplicate view updates.
@MainActor
protocol ModelObserver: AnyObject, Sendable {
    /// Used by the ``ModelObserver`` protocol to prevent duplicate view updates.
    var currentViewModelObservationID: UUID? { get set }

    /// The observer's position in creation order, used to handle pending changes
    /// outermost observer first (see ``ModelObserverUpdateBatch``).
    ///
    /// A view graph node is always created after its ancestors, so a node's
    /// sequence number is greater than that of any of its ancestors. Observers
    /// that sit above the view graph (the app and its windows) use 0.
    var observerSequence: UInt64 { get }

    /// This method is called at most once after a call to `observe()` if an object conforming to
    /// `Observable` used in the `computation` closure of the last call to ``observe(with:_:)``
    /// has changed.
    ///
    /// When this method has been called, it will not be called again until the next call to
    /// ``observe(with:_:)``.
    ///
    /// - Parameter backend: The backend passed to the last call to ``observe(with:_:)``.
    func viewModelDidChange<Backend: BaseAppBackend>(backend: Backend)
}

extension ModelObserver {
    /// Performs a computation and tracks accesses to properties of objects conforming to
    /// `Observable` inside the computation. The next time one of those properties changes,
    /// ``viewModelDidChange(backend:)`` will be called.
    ///
    /// If this method is called multiple times, only the last call will be tracked. The reason is that view
    /// updates may be caused by other triggers. If all of those would be tracked, view updates would
    /// multiply.
    ///
    /// - Parameters:
    ///   - backend: The backend used to schedule calls to
    ///     ``viewModelDidChange(backend:)`` on the main thread. A strong reference will be
    ///     held until that call has been made.
    ///   - computation: The computation to be tracked. Usually, accesses to a view's `body`
    ///     property will be encapsulated in this closure.
    /// - Returns: The result of the computation.
    func observe<Backend: BaseAppBackend, Result>(
        with backend: Backend,
        _ computation: () -> Result
    ) -> Result {
        let observationTrackingID = UUID()
        self.currentViewModelObservationID = observationTrackingID
        let sequence = observerSequence
        return ObservationPolyfillCore.withObservationTracking {
            computation()
        } onChange: { [backend, weak self] in
            ModelObserverUpdateBatch.shared.enqueue(sequence, backend: backend) { [weak self] in
                guard
                    self?.currentViewModelObservationID == observationTrackingID
                else { return }
                self?.viewModelDidChange(backend: backend)
            }
        }
    }
}

/// Collects the changes reported to ``ModelObserver``s and handles them together,
/// once per main loop iteration, outermost observer first.
///
/// Observation records a property access in every enclosing tracking scope, and
/// a node computes its children's layouts inside its own tracking scope, so a
/// single change notifies the node that read the property as well as each of its
/// ancestors. If each of those notifications were handled separately (usually
/// innermost first), every ancestor would lay out its entire subtree again in
/// turn. Handling the outermost observer first means that its update re-runs its
/// descendants' tracking, giving them new observation IDs, so their own pending
/// notifications are skipped.
final class ModelObserverUpdateBatch: Sendable {
    /// The batch shared by all observers.
    static let shared = ModelObserverUpdateBatch()

    private struct State {
        /// Pending updates along with their observer's sequence number.
        var pending: [(sequence: UInt64, action: @MainActor @Sendable () -> Void)] = []
        /// Whether a flush has been scheduled on the main thread.
        var isFlushScheduled = false
        /// The most recently handed out observer sequence number.
        var lastSequence: UInt64 = 0
    }

    private let state = Mutex(State())

    /// Gets the next observer sequence number (starting at 1).
    func nextSequence() -> UInt64 {
        state.withLock { state in
            state.lastSequence += 1
            return state.lastSequence
        }
    }

    /// Queues an update to run in the next flush.
    ///
    /// Can be called from any thread (Observation calls `onChange` on whichever
    /// thread modified the observed property).
    ///
    /// - Parameters:
    ///   - sequence: The observer's sequence number. Lower numbers run first.
    ///   - backend: The backend used to schedule the flush on the main thread.
    ///   - action: The update to run.
    func enqueue<Backend: BaseAppBackend>(
        _ sequence: UInt64,
        backend: Backend,
        _ action: @escaping @MainActor @Sendable () -> Void
    ) {
        let shouldScheduleFlush = state.withLock { state in
            state.pending.append((sequence, action))
            defer { state.isFlushScheduled = true }
            return !state.isFlushScheduled
        }
        if shouldScheduleFlush {
            backend.runInMainThread {
                self.flush()
            }
        }
    }

    /// Runs all pending updates in ascending order of sequence number.
    @MainActor
    private func flush() {
        let pending = state.withLock { state in
            defer {
                state.pending = []
                state.isFlushScheduled = false
            }
            return state.pending
        }

        // Updates from the same observer (or from observers with the same
        // sequence number) keep the order in which they arrived.
        let ordered = pending.enumerated().sorted { first, second in
            (first.element.sequence, first.offset) < (second.element.sequence, second.offset)
        }
        for update in ordered {
            update.element.action()
        }
    }
}
