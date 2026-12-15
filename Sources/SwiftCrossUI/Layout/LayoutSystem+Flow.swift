extension LayoutSystem {
    /// Computes the layout of a ``Flow`` (or of a ``ForEach`` or ``Group``
    /// inheriting a flow layout through ``EnvironmentValues/flowLineSpacing``).
    ///
    /// Each child is proposed the full proposed width (and an unspecified
    /// height), and the children are then placed into lines as described by
    /// ``flowFrames(of:width:spacing:lineSpacing:)``.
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
        let results = children.map { child in
            child.computeLayout(
                proposedSize: ProposedViewSize(width, nil),
                environment: environment
            )
        }

        let (_, size) = flowFrames(
            of: results.map { $0.participatesInStackLayouts ? $0.size : nil },
            width: width,
            spacing: Double(environment.layoutSpacing),
            lineSpacing: Double(environment.flowLineSpacing ?? 0)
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
        let (positions, _) = flowFrames(
            of: results.map { $0.participatesInStackLayouts ? $0.size : nil },
            width: layout.size.width,
            spacing: Double(environment.layoutSpacing),
            lineSpacing: Double(environment.flowLineSpacing ?? 0)
        )

        for (index, position) in positions.enumerated() {
            guard let position else {
                continue
            }
            backend.setPosition(ofChildAt: index, in: container, to: position.vector)
        }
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
    /// - Returns: The position of each child (`nil` for hidden children), and
    ///   the size of the whole flow. The flow is as wide as its widest line,
    ///   so that it hugs its content when it doesn't need to wrap.
    static func flowFrames(
        of sizes: [ViewSize?],
        width: Double?,
        spacing: Double,
        lineSpacing: Double
    ) -> (positions: [Position?], size: ViewSize) {
        var positions = [Position?](repeating: nil, count: sizes.count)

        var x = 0.0
        var y = 0.0
        var lineHeight = 0.0
        var widestLine = 0.0
        var lineIsEmpty = true

        for (index, size) in sizes.enumerated() {
            guard let size else {
                continue
            }

            if !lineIsEmpty, let width, x + spacing + size.width > width {
                // Start a new line
                y += lineHeight + lineSpacing
                x = 0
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

        return (positions, ViewSize(widestLine, y + lineHeight))
    }
}
