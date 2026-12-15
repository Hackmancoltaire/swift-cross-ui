import DummyBackend
import Foundation
import Testing

@testable import SwiftCrossUI

@Suite("ModelObserverUpdateBatch tests")
struct ModelObserverUpdateBatchTests {
    @MainActor
    final class Log: Sendable {
        var entries: [String] = []
    }

    @Test("Queued updates run together, outermost observer first")
    @MainActor
    func testUpdateOrder() async {
        let backend = DummyBackend()
        let batch = ModelObserverUpdateBatch()
        let log = Log()

        batch.enqueue(3, backend: backend) { log.entries.append("3") }
        batch.enqueue(1, backend: backend) { log.entries.append("1a") }
        batch.enqueue(2, backend: backend) { log.entries.append("2") }
        batch.enqueue(1, backend: backend) { log.entries.append("1b") }
        #expect(log.entries.isEmpty)

        // DummyBackend schedules work with DispatchQueue.main.async, so the batch's
        // flush runs before this continuation resumes.
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume()
            }
        }

        #expect(log.entries == ["1a", "1b", "2", "3"])
    }

    @Test("Observer sequence numbers increase in creation order")
    @MainActor
    func testSequenceNumbers() {
        let parent = ViewGraphHelpers.makeNode(for: EmptyView())
        let child = ViewGraphHelpers.makeNode(for: EmptyView())
        #expect(parent.observerSequence > 0)
        #expect(parent.observerSequence < child.observerSequence)
    }
}
