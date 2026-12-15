import Testing

@testable import SwiftCrossUI

@Suite("ObservablePropertyFields tests")
struct ObservablePropertyFieldsTests {
    struct TestView: View {
        var label = "Label"
        // Stored without property wrapper syntax so that the test can access them.
        var first = State(wrappedValue: 0)
        var count = 1
        var second = State(wrappedValue: "Value")

        var body: some View {
            Text(label)
        }
    }

    @Test("Finds a view's observable properties, including on later lookups")
    @MainActor
    func testObservableProperties() {
        // The second lookup for the type is served from the cache, so it must
        // read the second view's properties, not the first's.
        for _ in 0..<2 {
            let view = TestView()
            let properties = ObservablePropertyFields.properties(of: view)
            #expect(properties.count == 2)
            #expect(properties.first?.didChange === view.first.didChange)
            #expect(properties.last?.didChange === view.second.didChange)
        }
    }

    @Test("View type names omit generic parameters")
    func testViewTypeNames() {
        #expect(ViewGraphSnapshotter.name(of: VStack<Text>.self) == "VStack")
        #expect(ViewGraphSnapshotter.name(of: VStack<Text>.self) == "VStack")
        #expect(ViewGraphSnapshotter.name(of: TestView.self) == "TestView")
    }
}
