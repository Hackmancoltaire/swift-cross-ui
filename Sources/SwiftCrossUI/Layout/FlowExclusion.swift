/// A rectangle at the top leading or top trailing corner of a ``Flow`` that
/// the flow's lines wrap around, such as the space taken by a figure placed
/// beside a paragraph.
///
/// Lines that start above ``height`` are made ``width`` narrower on the
/// excluded side. Lines below it use the flow's full width.
///
/// - SeeAlso: ``View/flowExclusion(_:)``
public struct FlowExclusion: Hashable, Sendable {
    /// A side of a flow.
    public enum Side: Hashable, Sendable {
        /// The leading side.
        case leading
        /// The trailing side.
        case trailing
    }

    /// The width of the excluded area (including any gap between it and the
    /// flow's content).
    public var width: Double
    /// The height of the excluded area, measured from the top of the flow.
    public var height: Double
    /// The side of the flow that the excluded area is on.
    public var side: Side

    /// Creates a flow exclusion.
    ///
    /// - Parameters:
    ///   - width: The width of the excluded area (including any gap between
    ///     it and the flow's content).
    ///   - height: The height of the excluded area, measured from the top of
    ///     the flow.
    ///   - side: The side of the flow that the excluded area is on.
    public init(width: Double, height: Double, side: Side) {
        self.width = width
        self.height = height
        self.side = side
    }
}
