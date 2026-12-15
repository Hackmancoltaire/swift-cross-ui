/// A vertical column of blocks with figures floated beside them, like
/// pictures in a printed article.
///
/// Which children are blocks and which are figures (and which block each
/// figure belongs to) is described by a ``FloatColumnSpec``; see its
/// documentation for how the column is laid out. The column is as wide as the
/// width proposed to it.
///
/// Blocks are laid out with a ``FlowExclusion`` for the figures beside them,
/// so a block containing a ``Flow`` (such as a paragraph of words) wraps
/// around them.
///
/// Like a stack's layout, a float column's layout is inherited by a
/// ``ForEach`` or ``Group`` placed directly inside it, so the column's
/// children can be generated dynamically. Place figures after the blocks so
/// that they're drawn over them.
///
/// ```swift
/// FloatColumn(FloatColumnSpec(anchors: [nil, nil, 0])) {
///     Flow(spacing: 4) {
///         ForEach(firstParagraph, id: \.self) { Text($0) }
///     }
///     Flow(spacing: 4) {
///         ForEach(secondParagraph, id: \.self) { Text($0) }
///     }
///     Color.blue.frame(width: 100, height: 100)
/// }
/// ```
public struct FloatColumn<Content: View>: View {
    public var body: Content

    /// The column's layout description.
    private var spec: FloatColumnSpec

    /// Creates a float column.
    ///
    /// - Parameters:
    ///   - spec: Describes which children are blocks and which are figures.
    ///   - content: The content of the column.
    public init(_ spec: FloatColumnSpec, @ViewBuilder content: () -> Content) {
        body = content()
        self.spec = spec
    }

    public func asWidget<Backend: BaseAppBackend>(
        _ children: any ViewGraphNodeChildren,
        backend: Backend
    ) -> Backend.Widget {
        let container = backend.createContainer()
        for (index, child) in children.widgets(for: backend).enumerated() {
            backend.insert(child, into: container, at: index)
        }
        return container
    }

    /// The environment that the column's children are laid out in. Setting
    /// ``EnvironmentValues/floatColumn`` is what makes a nested ``ForEach``
    /// or ``Group`` lay out as part of the column.
    private func columnEnvironment(_ environment: EnvironmentValues) -> EnvironmentValues {
        environment
            .with(\.layoutOrientation, .vertical)
            .with(\.layoutAlignment, .leading)
            .with(\.usesZStackLayout, false)
            .with(\.flowLineSpacing, nil)
            .with(\.floatColumn, spec)
    }

    public func computeLayout<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        children: any ViewGraphNodeChildren,
        proposedSize: ProposedViewSize,
        environment: EnvironmentValues,
        backend: Backend
    ) -> ViewLayoutResult {
        var cache = (children as? TupleViewChildren)?.stackLayoutCache ?? StackLayoutCache.initial
        let result = LayoutSystem.computeFloatColumnLayout(
            children: layoutableChildren(backend: backend, children: children),
            cache: &cache,
            proposedSize: proposedSize,
            environment: columnEnvironment(environment)
        )
        (children as? TupleViewChildren)?.stackLayoutCache = cache
        return result
    }

    public func commit<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        children: any ViewGraphNodeChildren,
        layout: ViewLayoutResult,
        environment: EnvironmentValues,
        backend: Backend
    ) {
        let cache = (children as? TupleViewChildren)?.stackLayoutCache ?? StackLayoutCache.initial
        LayoutSystem.commitFloatColumnLayout(
            container: widget,
            children: layoutableChildren(backend: backend, children: children),
            cache: cache,
            layout: layout,
            environment: columnEnvironment(environment),
            backend: backend
        )
    }
}
