extension LayoutSystem {
    /// Computes the layout of a ``Flow`` (or of a ``ForEach`` or ``Group``
    /// inheriting a flow layout through ``EnvironmentValues/flowLineSpacing``).
    ///
    /// Each child is proposed the full proposed width (and an unspecified
    /// height), and the children are then placed into lines as described by
    /// ``flowFrames(of:width:spacing:lineSpacing:exclusion:)``.
    ///
    /// A flow with more than one child wraps around
    /// ``EnvironmentValues/flowExclusion``, and lays its children out without
    /// it. A flow with a single child (such as a ``Flow`` containing a
    /// ``ForEach``) passes the exclusion on to its child instead.
    ///
    /// - Parameters:
    ///   - children: The children to lay out.
    ///   - proposedSize: The size proposed to the flow. Only its width is used.
    ///   - environment: The environment to lay the children out in.
    /// - Returns: The flow's layout result.
    @MainActor
    static func computeFlowLayout(
        children: [LayoutableChild],
        proposedSize: ProposedViewSize,
        environment: EnvironmentValues
    ) -> ViewLayoutResult {
        let width = proposedSize.width.flatMap { $0.isFinite ? $0 : nil }
        let exclusion = flowExclusion(childCount: children.count, environment: environment)
        let childEnvironment =
            exclusion == nil ? environment : environment.with(\.flowExclusion, nil)
        let results = children.map { child in
            child.computeLayout(
                proposedSize: ProposedViewSize(width, nil),
                environment: childEnvironment
            )
        }

        let (_, size) = flowFrames(
            of: results.map { $0.participatesInStackLayouts ? $0.size : nil },
            width: width,
            spacing: Double(environment.layoutSpacing),
            lineSpacing: Double(environment.flowLineSpacing ?? 0),
            exclusion: exclusion
        )

        return ViewLayoutResult(
            size: size,
            childResults: results,
            participateInStackLayoutsWhenEmpty: results
                .contains(where: \.participateInStackLayoutsWhenEmpty)
        )
    }

    /// Commits a layout computed by
    /// ``computeFlowLayout(children:proposedSize:environment:)``.
    ///
    /// The children's positions are recomputed from their committed sizes,
    /// wrapping at the width of the flow's layout.
    ///
    /// - Parameters:
    ///   - container: The flow's container widget.
    ///   - children: The children to commit and position.
    ///   - layout: The flow's computed layout.
    ///   - environment: The environment that the layout was computed in.
    ///   - backend: The backend used to create `container`.
    @MainActor
    static func commitFlowLayout<Backend: BaseAppBackend>(
        container: Backend.Widget,
        children: [LayoutableChild],
        layout: ViewLayoutResult,
        environment: EnvironmentValues,
        backend: Backend
    ) {
        backend.setSize(of: container, to: layout.size.vector)

        let results = children.map { $0.commit() }
        let sizes = results.map { $0.participatesInStackLayouts ? $0.size : nil }
        let spacing = Double(environment.layoutSpacing)
        let lineSpacing = Double(environment.flowLineSpacing ?? 0)

        var (positions, size) = flowFrames(
            of: sizes,
            width: layout.size.width,
            spacing: spacing,
            lineSpacing: lineSpacing,
            exclusion: flowExclusion(childCount: children.count, environment: environment)
        )
        if size != layout.size {
            // The layout was computed without the exclusion (exclusions are
            // ignored when the proposed width is unspecified).
            (positions, _) = flowFrames(
                of: sizes,
                width: layout.size.width,
                spacing: spacing,
                lineSpacing: lineSpacing
            )
        }

        for (index, position) in positions.enumerated() {
            guard let position else {
                continue
            }
            backend.setPosition(ofChildAt: index, in: container, to: position.vector)
        }
    }

    /// The exclusion that a flow with the given number of children wraps
    /// around.
    ///
    /// A flow with a single child (such as a ``Flow`` containing a single
    /// ``ForEach``) leaves the exclusion to its child.
    static func flowExclusion(
        childCount: Int,
        environment: EnvironmentValues
    ) -> FlowExclusion? {
        childCount > 1 ? environment.flowExclusion : nil
    }

    /// Places children of the given sizes into lines.
    ///
    /// Children are placed from leading to trailing. A child that doesn't fit
    /// on the current line starts a new line, unless it would be the first
    /// child on the line (a child wider than `width` gets a line of its own).
    /// Each line is as tall as its tallest child, and children are aligned to
    /// the top of their line.
    ///
    /// - Parameters:
    ///   - sizes: The size of each child, or `nil` for children that don't
    ///     participate in the layout (hidden children). Hidden children take
    ///     no space and get no spacing.
    ///   - width: The width to wrap at. If `nil`, all children are placed on a
    ///     single line.
    ///   - spacing: The spacing between adjacent children on a line.
    ///   - lineSpacing: The spacing between lines.
    ///   - exclusion: An area at the top corner of the flow to wrap around.
    ///     Lines starting above its height are made narrower by its width (on
    ///     the leading side, they also start after it). Ignored if `width` is
    ///     `nil`.
    /// - Returns: The position of each child (`nil` for hidden children), and
    ///   the size of the whole flow. The flow is as wide as its widest line,
    ///   so that it hugs its content when it doesn't need to wrap, or as wide
    ///   as `width` when it wraps around an exclusion.
    static func flowFrames(
        of sizes: [ViewSize?],
        width: Double?,
        spacing: Double,
        lineSpacing: Double,
        exclusion: FlowExclusion? = nil
    ) -> (positions: [Position?], size: ViewSize) {
        var positions = [Position?](repeating: nil, count: sizes.count)
        let exclusion = width == nil ? nil : exclusion

        /// The x coordinate that a line starting at `y` starts at.
        func lineStart(_ y: Double) -> Double {
            guard let exclusion, exclusion.side == .leading, y < exclusion.height else {
                return 0
            }
            return exclusion.width
        }

        /// The x coordinate that a line starting at `y` must end before.
        func lineEnd(_ y: Double) -> Double? {
            guard let width else {
                return nil
            }
            guard let exclusion, exclusion.side == .trailing, y < exclusion.height else {
                return width
            }
            return width - exclusion.width
        }

        var x = 0.0
        var y = 0.0
        var lineHeight = 0.0
        var widestLine = 0.0
        var lineIsEmpty = true

        for (index, size) in sizes.enumerated() {
            guard let size else {
                continue
            }

            if lineIsEmpty {
                x = lineStart(y)
            } else if let end = lineEnd(y), x + spacing + size.width > end {
                // Start a new line
                y += lineHeight + lineSpacing
                x = lineStart(y)
                lineHeight = 0
                lineIsEmpty = true
            }

            if !lineIsEmpty {
                x += spacing
            }

            positions[index] = Position(x, y)
            x += size.width
            lineIsEmpty = false
            widestLine = max(widestLine, x)
            lineHeight = max(lineHeight, size.height)
        }

        if exclusion != nil, let width {
            // The flow's lines are positioned relative to the exclusion, which
            // is relative to the proposed width.
            widestLine = width
        }

        return (positions, ViewSize(widestLine, y + lineHeight))
    }
}
