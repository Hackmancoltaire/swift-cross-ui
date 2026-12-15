extension LayoutSystem {
    /// Computes the layout of a ``FloatColumn`` (or of a ``ForEach`` or
    /// ``Group`` inheriting a float column layout through
    /// ``EnvironmentValues/floatColumn``).
    ///
    /// If the number of children doesn't match the column's
    /// ``FloatColumnSpec/anchors``, the children are assumed to be wrappers
    /// (such as a single ``ForEach``) that generate the column's actual
    /// children. They're laid out one under another with the float column
    /// layout passed on to them.
    ///
    /// Otherwise, figures are proposed their ideal size, and blocks are
    /// proposed the column's width along with a ``FlowExclusion`` for the
    /// figures beside them. Blocks whose figures may be placed at the leading
    /// edge are laid out a second time if the leading edge doesn't work out
    /// (see ``FloatColumnSpec``).
    ///
    /// - Parameters:
    ///   - children: The children to lay out.
    ///   - cache: Stores the sides chosen for figures, for use by the commit.
    ///   - proposedSize: The size proposed to the column.
    ///   - environment: The environment to lay the children out in. Must have
    ///     ``EnvironmentValues/floatColumn`` set.
    /// - Returns: The column's layout result.
    @MainActor
    static func computeFloatColumnLayout(
        children: [LayoutableChild],
        cache: inout StackLayoutCache,
        proposedSize: ProposedViewSize,
        environment: EnvironmentValues
    ) -> ViewLayoutResult {
        guard
            let spec = environment.floatColumn,
            children.count == spec.anchors.count,
            let width = proposedSize.width,
            width.isFinite
        else {
            let results = children.map { child in
                child.computeLayout(proposedSize: proposedSize, environment: environment)
            }
            let size = ViewSize(
                results.map(\.size.width).max() ?? 0,
                results.map(\.size.height).reduce(0, +)
            )
            return ViewLayoutResult(size: size, childResults: results)
        }

        // The column's children lay out their own children normally.
        let childEnvironment = environment
            .with(\.floatColumn, nil)
            .with(\.flowExclusion, nil)

        var results = [ViewLayoutResult?](repeating: nil, count: children.count)

        // Figures first, at their ideal size.
        for (index, anchor) in spec.anchors.enumerated() where anchor != nil {
            results[index] = children[index].computeLayout(
                proposedSize: .unspecified,
                environment: childEnvironment
            )
        }
        let figureSizes = results.map { $0?.size }

        var plan = FloatColumnPlan(spec: spec, width: width)
        var leadingBlocks: Set<Int> = []
        for (index, anchor) in spec.anchors.enumerated() where anchor == nil {
            if let figures = plan.leadingFigureStack(sizes: figureSizes) {
                let exclusion = FlowExclusion(
                    width: spec.leadingInset + figures.width + spec.figureGap,
                    height: figures.height,
                    side: .leading
                )
                let result = children[index].computeLayout(
                    proposedSize: ProposedViewSize(width, nil),
                    environment: childEnvironment.with(\.flowExclusion, exclusion)
                )
                // Only keep the figures on the leading edge if the block is
                // at least as tall as them (otherwise they would overlap the
                // next block).
                if result.size.height >= figures.height {
                    leadingBlocks.insert(plan.block)
                    plan.placeFiguresAtLeadingEdge(sizes: figureSizes)
                    results[index] = result
                    plan.endBlock(height: result.size.height)
                    continue
                }
            }

            plan.placeFiguresAtTrailingEdge(anchoredUpTo: plan.block, sizes: figureSizes)
            let result = children[index].computeLayout(
                proposedSize: ProposedViewSize(width, nil),
                environment: childEnvironment.with(\.flowExclusion, plan.exclusion)
            )
            results[index] = result
            plan.endBlock(height: result.size.height)
        }

        // Figures anchored to blocks that don't exist.
        plan.placeFiguresAtTrailingEdge(anchoredUpTo: .max, sizes: figureSizes)

        cache = StackLayoutCache.initial
        cache.floatColumnLeadingBlocks = leadingBlocks

        return ViewLayoutResult(
            size: ViewSize(width, plan.height),
            childResults: results.map { $0 ?? .leafView(size: .zero) }
        )
    }

    /// Commits a layout computed by
    /// ``computeFloatColumnLayout(children:cache:proposedSize:environment:)``.
    ///
    /// The children's positions are recomputed from their committed sizes and
    /// the sides chosen for figures during layout.
    ///
    /// - Parameters:
    ///   - container: The column's container widget.
    ///   - children: The children to commit and position.
    ///   - cache: The cache that the layout was computed with.
    ///   - layout: The column's computed layout.
    ///   - environment: The environment that the layout was computed in.
    ///   - backend: The backend used to create `container`.
    @MainActor
    static func commitFloatColumnLayout<Backend: BaseAppBackend>(
        container: Backend.Widget,
        children: [LayoutableChild],
        cache: StackLayoutCache,
        layout: ViewLayoutResult,
        environment: EnvironmentValues,
        backend: Backend
    ) {
        backend.setSize(of: container, to: layout.size.vector)
        let results = children.map { $0.commit() }

        guard let spec = environment.floatColumn, children.count == spec.anchors.count else {
            var y = 0.0
            for (index, result) in results.enumerated() {
                backend.setPosition(ofChildAt: index, in: container, to: Position(0, y).vector)
                y += result.size.height
            }
            return
        }

        let sizes = results.map { Optional($0.size) }
        var plan = FloatColumnPlan(spec: spec, width: layout.size.width)
        for (index, anchor) in spec.anchors.enumerated() where anchor == nil {
            if cache.floatColumnLeadingBlocks.contains(plan.block) {
                plan.placeFiguresAtLeadingEdge(sizes: sizes)
            } else {
                plan.placeFiguresAtTrailingEdge(anchoredUpTo: plan.block, sizes: sizes)
            }
            backend.setPosition(ofChildAt: index, in: container, to: Position(0, plan.y).vector)
            plan.endBlock(height: results[index].size.height)
        }
        plan.placeFiguresAtTrailingEdge(anchoredUpTo: .max, sizes: sizes)

        for (index, position) in plan.figurePositions {
            backend.setPosition(ofChildAt: index, in: container, to: position.vector)
        }
    }
}

/// Places a float column's blocks and figures, from top to bottom.
///
/// Used by both the compute and commit phases of float column layouts so that
/// they agree on where everything goes.
struct FloatColumnPlan {
    let spec: FloatColumnSpec
    let width: Double

    /// The index (counting blocks only) of the next block.
    var block = 0
    /// The top of the next block.
    var y = 0.0
    /// The bottom of the lowest figure placed at the trailing edge so far.
    var trailingFiguresBottom = 0.0
    /// The width of the widest trailing figure still beside the next block.
    var trailingFiguresWidth = 0.0
    /// The position of each placed figure, by child index.
    var figurePositions: [(index: Int, position: Position)] = []
    /// The indices of the placed figures.
    var placedFigures: Set<Int> = []

    init(spec: FloatColumnSpec, width: Double) {
        self.spec = spec
        self.width = width
    }

    /// The height of the column so far (including figures).
    var height: Double {
        let blocksBottom = y - (block > 0 ? spec.spacing : 0)
        return max(blocksBottom, trailingFiguresBottom)
    }

    /// The area that the next block must wrap around: the trailing figures
    /// still beside it.
    var exclusion: FlowExclusion? {
        guard trailingFiguresBottom > y else {
            return nil
        }
        return FlowExclusion(
            width: trailingFiguresWidth + spec.figureGap,
            height: trailingFiguresBottom - y,
            side: .trailing
        )
    }

    /// Places the unplaced figures of blocks up to and including `anchor` at
    /// the trailing edge, starting at the top of the next block or under the
    /// previous figure.
    mutating func placeFiguresAtTrailingEdge(anchoredUpTo anchor: Int, sizes: [ViewSize?]) {
        for (index, figureAnchor) in spec.anchors.enumerated() {
            guard
                let figureAnchor,
                figureAnchor <= anchor,
                !placedFigures.contains(index),
                let size = sizes[index]
            else {
                continue
            }

            // Keep at least figureSpacing between this figure and the previous
            // one, even if the previous one ended above the top of this block.
            let top = placedFigures.isEmpty ? y : max(y, trailingFiguresBottom + spec.figureSpacing)
            placedFigures.insert(index)

            if trailingFiguresBottom > y {
                trailingFiguresWidth = max(trailingFiguresWidth, size.width)
            } else {
                trailingFiguresWidth = size.width
            }
            figurePositions.append((index, Position(width - size.width, top)))
            trailingFiguresBottom = top + size.height
        }
    }

    /// The size of the next block's figures stacked at the leading edge, or
    /// `nil` if they can't go there (not all of them prefer the leading edge,
    /// the block has no figures, or a trailing figure is still beside the
    /// block).
    func leadingFigureStack(sizes: [ViewSize?]) -> (width: Double, height: Double)? {
        guard trailingFiguresBottom <= y else {
            return nil
        }

        let figures = spec.anchors.indices.filter { index in
            spec.anchors[index] == block && !placedFigures.contains(index)
        }
        guard !figures.isEmpty, figures.allSatisfy(spec.prefersLeading) else {
            return nil
        }

        let figureSizes = figures.compactMap { sizes[$0] }
        let width = figureSizes.map(\.width).max() ?? 0
        let height = figureSizes.map(\.height).reduce(0, +)
            + Double(max(0, figureSizes.count - 1)) * spec.figureSpacing
        return (width, height)
    }

    /// Places the next block's figures one under another at the leading edge,
    /// starting at the top of the block.
    mutating func placeFiguresAtLeadingEdge(sizes: [ViewSize?]) {
        var top = y
        for index in spec.anchors.indices
            where spec.anchors[index] == block && !placedFigures.contains(index)
        {
            guard let size = sizes[index] else {
                continue
            }
            placedFigures.insert(index)
            figurePositions.append((index, Position(spec.leadingInset, top)))
            top += size.height + spec.figureSpacing
        }
    }

    /// Moves past the next block, which is `height` tall.
    mutating func endBlock(height: Double) {
        y += height + spec.spacing
        block += 1
    }
}
