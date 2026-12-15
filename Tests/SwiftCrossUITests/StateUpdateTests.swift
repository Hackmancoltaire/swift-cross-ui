import DummyBackend
import Foundation
import Testing

@testable import SwiftCrossUI

@Suite("State update tests")
struct StateUpdateTests {
    final class Model: SwiftCrossUI.ObservableObject, @unchecked Sendable {
        @SwiftCrossUI.Published var count = 0
        var bodyEvaluations = 0
    }

    struct CounterView: View {
        @State var model: Model

        var body: some View {
            model.bodyEvaluations += 1
            return VStack {
                Text("\(model.count)")
            }
        }
    }

    /// Gives the publisher's update handling time to reach the main thread.
    @MainActor
    func waitForStateUpdates() async throws {
        try await Task.sleep(nanoseconds: 200_000_000)
    }

    @Test("A state change updates the view")
    @MainActor
    func testStateChangeUpdatesView() async throws {
        let model = Model()
        let node = ViewGraphHelpers.committedNode(
            for: CounterView(model: model),
            proposedSize: ProposedViewSize(100, 100)
        )

        let evaluations = model.bodyEvaluations
        model.count += 1
        try await waitForStateUpdates()

        #expect(model.bodyEvaluations > evaluations)
        withExtendedLifetime(node) {}
    }

    @Test("A state change already taken into account by a layout pass is skipped")
    @MainActor
    func testRedundantUpdateIsSkipped() async throws {
        let model = Model()
        let node = ViewGraphHelpers.committedNode(
            for: CounterView(model: model),
            proposedSize: ProposedViewSize(100, 100)
        )

        model.count += 1
        // Lay the view out again before the state update runs, as an ancestor's
        // update would.
        _ = node.computeLayout(
            proposedSize: ProposedViewSize(200, 200),
            environment: ViewGraphHelpers.environment
        )
        _ = node.commit()

        let evaluations = model.bodyEvaluations
        try await waitForStateUpdates()

        #expect(model.bodyEvaluations == evaluations)
    }
}
