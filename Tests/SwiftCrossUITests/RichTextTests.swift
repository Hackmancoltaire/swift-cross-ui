import Testing

import DummyBackend
@testable @_spi(Backends) import SwiftCrossUI

@Suite("Testing for RichText")
struct RichTextTests {
    static let runs = [
        RichTextRun("The quick "),
        RichTextRun("brown", isBold: true),
        RichTextRun(" fox jumps over the "),
        RichTextRun("lazy dog", color: .blue, link: 0),
        RichTextRun("."),
    ]

    @MainActor
    @Test(
        "Backends without rich text fall back to plain text",
        arguments: [ProposedViewSize(80, nil), ProposedViewSize(nil, nil)]
    )
    func plainTextFallback(_ proposedSize: ProposedViewSize) throws {
        let text = Self.runs.map(\.text).joined()

        let node = ViewGraphHelpers.committedNode(
            for: RichText(Self.runs),
            proposedSize: proposedSize
        )
        let widget = try #require(node.widget as? DummyBackend.TextView)
        #expect(widget.content == text)

        let expectedSize = TextRenderingHelpers.sizeOfText(
            text,
            proposedSize: ProposedViewSize(proposedSize.width, nil)
        )
        #expect(widget.size == expectedSize)
    }

    @MainActor
    @Test("Runs resolve their font from the environment")
    func runFonts() {
        let environment = ViewGraphHelpers.environment
        let base = environment.resolvedFont

        let plain = RichTextRun("a").resolveFont(in: environment)
        #expect(plain == base)

        let boldItalic = RichTextRun("a", isBold: true, isItalic: true)
            .resolveFont(in: environment)
        #expect(boldItalic.weight == .bold)
        #expect(boldItalic.isItalic)
        #expect(boldItalic.pointSize == base.pointSize)
    }
}
