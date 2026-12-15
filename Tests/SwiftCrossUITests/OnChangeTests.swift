import DummyBackend
import Foundation
import Testing

@testable import SwiftCrossUI

@Suite("onChange tests")
struct OnChangeTests {
    final class Counters: @unchecked Sendable {
        var actions = 0
        var bodyEvaluations = 0
    }

    struct CountingView: View {
        var counters: Counters

        var body: some View {
            counters.bodyEvaluations += 1
            return VStack {
                Text("Content")
            }
        }
    }

    struct TestView: View {
        var value: Int
        var counters: Counters

        var body: some View {
            CountingView(counters: counters)
                .onChange(of: value) {
                    counters.actions += 1
                }
        }
    }

    @Test("onChange runs its action once per change without updating its content again")
    @MainActor
    func testOnChange() async throws {
        let counters = Counters()
        let node = ViewGraphHelpers.committedNode(
            for: TestView(value: 0, counters: counters),
            proposedSize: ProposedViewSize(100, 100)
        )
        #expect(counters.actions == 0)

        _ = ViewGraphHelpers.computeAndCommitExistingNode(
            node,
            with: TestView(value: 1, counters: counters),
            proposedSize: ProposedViewSize(100, 100)
        )
        #expect(counters.actions == 1)

        // Give any state updates triggered by the change time to run.
        let evaluations = counters.bodyEvaluations
        try await Task.sleep(nanoseconds: 200_000_000)

        #expect(counters.bodyEvaluations == evaluations)
        #expect(counters.actions == 1)
    }
}
