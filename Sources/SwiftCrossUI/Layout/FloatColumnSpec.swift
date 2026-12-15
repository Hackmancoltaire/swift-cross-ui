/// Describes how a ``FloatColumn`` lays out its children.
///
/// Each child of a float column is either a *block* (such as a paragraph of
/// text) or a *figure* anchored to one of the blocks. Blocks are placed one
/// under another at the column's full width. A block's figures are placed at
/// the column's trailing edge, starting at the top of the block (or under the
/// previous figure if that one extends past the top of the block), and the
/// flows inside each block wrap around every figure beside them.
///
/// A block's figures are placed at the leading edge instead (one under
/// another, starting at the top of the block) if all of them prefer the
/// leading edge, no figure from an earlier block is still beside the block,
/// and the block's content, wrapped beside them, is at least as tall as they
/// are. Otherwise they are placed at the trailing edge, where they may extend
/// beside the blocks that follow.
public struct FloatColumnSpec: Hashable, Sendable {
    /// For each child of the column, `nil` if the child is a block, or the
    /// index (counting blocks only) of the block that the child is a figure of.
    public var anchors: [Int?]
    /// For each child of the column, whether the child (a figure) would
    /// prefer to be placed at the leading edge of the column. Children
    /// without a corresponding element don't prefer the leading edge.
    public var prefersLeading: [Bool]
    /// The distance between the leading edge of the column and figures
    /// placed at the leading edge.
    public var leadingInset: Double
    /// The vertical spacing between blocks.
    public var spacing: Double
    /// The horizontal spacing between a figure and the content beside it.
    public var figureGap: Double
    /// The vertical spacing between a figure and the figure above it.
    public var figureSpacing: Double

    /// Creates a float column specification.
    ///
    /// - Parameters:
    ///   - anchors: For each child of the column, `nil` if the child is a
    ///     block, or the index (counting blocks only) of the block that the
    ///     child is a figure of.
    ///   - prefersLeading: For each child of the column, whether the child (a
    ///     figure) would prefer to be placed at the leading edge of the column.
    ///   - leadingInset: The distance between the leading edge of the column
    ///     and figures placed at the leading edge.
    ///   - spacing: The vertical spacing between blocks.
    ///   - figureGap: The horizontal spacing between a figure and the content
    ///     beside it.
    ///   - figureSpacing: The vertical spacing between a figure and the
    ///     figure above it.
    public init(
        anchors: [Int?],
        prefersLeading: [Bool] = [],
        leadingInset: Double = 0,
        spacing: Double = 10,
        figureGap: Double = 10,
        figureSpacing: Double = 10
    ) {
        self.anchors = anchors
        self.prefersLeading = prefersLeading
        self.leadingInset = leadingInset
        self.spacing = spacing
        self.figureGap = figureGap
        self.figureSpacing = figureSpacing
    }

    /// Whether the child at `index` prefers the leading edge.
    func prefersLeading(_ index: Int) -> Bool {
        prefersLeading.indices.contains(index) && prefersLeading[index]
    }
}
