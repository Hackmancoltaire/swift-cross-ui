import Testing

import DummyBackend
@testable @_spi(Backends) import SwiftCrossUI

@Suite("Testing for flow exclusions and float columns")
struct FloatColumnLayoutTests {
    /// Ten 20x10 boxes with no spacing.
    static let boxSizes = [ViewSize?](repeating: ViewSize(20, 10), count: 10)

    @Test("Trailing exclusion narrows the lines beside it")
    func trailingExclusion() {
        let (positions, size) = LayoutSystem.flowFrames(
            of: Self.boxSizes,
            width: 100,
            spacing: 0,
            lineSpacing: 0,
            exclusion: FlowExclusion(width: 40, height: 15, side: .trailing)
        )
        // Lines starting at y = 0 and y = 10 hold 3 boxes, the line starting
        // at y = 20 holds the remaining 4.
        #expect(positions[2] == Position(40, 0))
        #expect(positions[3] == Position(0, 10))
        #expect(positions[6] == Position(0, 20))
        #expect(positions[9] == Position(60, 20))
        #expect(size == ViewSize(100, 30))
    }

    @Test("Leading exclusion offsets the lines beside it")
    func leadingExclusion() {
        let (positions, size) = LayoutSystem.flowFrames(
            of: Self.boxSizes,
            width: 100,
            spacing: 0,
            lineSpacing: 0,
            exclusion: FlowExclusion(width: 40, height: 5, side: .leading)
        )
        #expect(positions[0] == Position(40, 0))
        #expect(positions[2] == Position(80, 0))
        #expect(positions[3] == Position(0, 10))
        #expect(positions[8] == Position(0, 20))
        #expect(size == ViewSize(100, 30))
    }

    @Test("Exclusions are ignored without a width")
    func exclusionWithoutWidth() {
        let (positions, size) = LayoutSystem.flowFrames(
            of: Self.boxSizes,
            width: nil,
            spacing: 0,
            lineSpacing: 0,
            exclusion: FlowExclusion(width: 40, height: 5, side: .leading)
        )
        #expect(positions[0] == Position(0, 0))
        #expect(size == ViewSize(200, 10))
    }

    /// A flow of `count` 20x10 boxes.
    @MainActor
    static func paragraph(_ count: Int) -> some View {
        Flow(spacing: 0, lineSpacing: 0) {
            ForEach(Array(0..<count), id: \.self) { _ in
                Color.blue.frame(width: 20, height: 10)
            }
        }
    }

    @MainActor
    @Test("Blocks wrap around trailing figures")
    func trailingFigure() {
        let spec = FloatColumnSpec(
            anchors: [nil, nil, 0],
            spacing: 5,
            figureGap: 0,
            figureSpacing: 0
        )
        let view = FloatColumn(spec) {
            Self.paragraph(10)
            Self.paragraph(10)
            Color.red.frame(width: 40, height: 25)
        }

        let node = ViewGraphHelpers.committedNode(
            for: view,
            proposedSize: ProposedViewSize(100, 1000)
        )
        let column = node.widget as! DummyBackend.Container
        // First block: three lines of 3 boxes beside the figure, then 1 box.
        #expect(column.children[0].widget.size == SIMD2(100, 40))
        // The figure is at the trailing edge, at the top of the first block.
        #expect(column.children[2].position == SIMD2(60, 0))
        // The second block is below the figure, so it isn't narrowed.
        #expect(column.children[1].position == SIMD2(0, 45))
        #expect(column.children[1].widget.size == SIMD2(100, 20))
        #expect(column.size == SIMD2(100, 65))
    }

    @MainActor
    @Test("Figures extend beside the following blocks")
    func figureBesideNextBlock() {
        let spec = FloatColumnSpec(
            anchors: [nil, nil, 0],
            spacing: 0,
            figureGap: 0,
            figureSpacing: 0
        )
        let view = FloatColumn(spec) {
            Self.paragraph(3)
            Self.paragraph(10)
            Color.red.frame(width: 40, height: 25)
        }

        let node = ViewGraphHelpers.committedNode(
            for: view,
            proposedSize: ProposedViewSize(100, 1000)
        )
        let column = node.widget as! DummyBackend.Container
        // The second block starts at y = 10 with 15 points of figure beside
        // it: two lines of 3 boxes, then a line of 4.
        #expect(column.children[1].position == SIMD2(0, 10))
        #expect(column.children[1].widget.size == SIMD2(100, 30))
    }

    @MainActor
    @Test("Figures go on the leading edge when they fit")
    func leadingFigure() {
        let spec = FloatColumnSpec(
            anchors: [nil, 0],
            prefersLeading: [false, true],
            spacing: 0,
            figureGap: 0,
            figureSpacing: 0
        )

        // Tall enough: 10 boxes beside a 40 point wide figure make 4 lines.
        let tallView = FloatColumn(spec) {
            Self.paragraph(10)
            Color.red.frame(width: 40, height: 20)
        }
        let tallColumn = ViewGraphHelpers.committedNode(
            for: tallView,
            proposedSize: ProposedViewSize(100, 1000)
        ).widget as! DummyBackend.Container
        #expect(tallColumn.children[1].position == SIMD2(0, 0))
        #expect(tallColumn.children[0].widget.size == SIMD2(100, 30))

        // Too short: a single line of text beside the figure falls back to the
        // trailing edge.
        let shortView = FloatColumn(spec) {
            Self.paragraph(2)
            Color.red.frame(width: 40, height: 20)
        }
        let shortColumn = ViewGraphHelpers.committedNode(
            for: shortView,
            proposedSize: ProposedViewSize(100, 1000)
        ).widget as! DummyBackend.Container
        #expect(shortColumn.children[1].position == SIMD2(60, 0))
    }

    @MainActor
    @Test("Float column layout is inherited by ForEach")
    func forEachInFloatColumn() {
        let spec = FloatColumnSpec(
            anchors: [nil, nil, 0],
            spacing: 5,
            figureGap: 0,
            figureSpacing: 0
        )
        let view = FloatColumn(spec) {
            ForEach(Array(0..<3), id: \.self) { index in
                if index < 2 {
                    Self.paragraph(10)
                } else {
                    Color.red.frame(width: 40, height: 25)
                }
            }
        }

        let node = ViewGraphHelpers.committedNode(
            for: view,
            proposedSize: ProposedViewSize(100, 1000)
        )
        let forEach = node.widget.getChildren()[0] as! DummyBackend.Container
        #expect(forEach.children[2].position == SIMD2(60, 0))
        #expect(forEach.children[1].position == SIMD2(0, 45))
    }
}
