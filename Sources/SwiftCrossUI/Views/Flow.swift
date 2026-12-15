/// A view that arranges its subviews from leading to trailing, wrapping them
/// onto new lines when they no longer fit within the proposed width.
///
/// Subviews are laid out in the order that they're declared, the same as an
/// ``HStack``, but each subview is proposed the flow's full width rather than
/// a share of it, and a subview that would overflow the current line starts a
/// new line instead. Each line is as tall as its tallest subview, and subviews
/// are aligned to the top of their line. A flow is as wide as its widest line.
///
/// Like a stack's layout, a flow's layout is inherited by a ``ForEach`` or
/// ``Group`` placed directly inside it, so a flow can be built from a dynamic
/// list of views.
///
/// ```swift
/// Flow(spacing: 4, lineSpacing: 4) {
///     ForEach(tags, id: \.self) { tag in
///         Text(tag)
///             .padding(4)
///             .background(Color.gray)
///     }
/// }
/// ```
public struct Flow<Content: View>: View {
    public var body: Content

    /// The amount of spacing to apply between adjacent children on a line.
    private var spacing: Int
    /// The amount of spacing to apply between lines.
    private var lineSpacing: Int

    /// Creates a flow with the given spacing.
    ///
    /// - Parameters:
    ///   - spacing: The amount of spacing to apply between adjacent children
    ///     on a line. Defaults to the default stack spacing.
    ///   - lineSpacing: The amount of spacing to apply between lines. Defaults
    ///     to the default stack spacing.
    ///   - content: The content of the flow.
    public init(
        spacing: Int? = nil,
        lineSpacing: Int? = nil,
        @ViewBuilder _ content: () -> Content
    ) {
        body = content()
        self.spacing = spacing ?? VStack<EmptyView>.defaultSpacing
        self.lineSpacing = lineSpacing ?? VStack<EmptyView>.defaultSpacing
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

    /// The environment that the flow's children are laid out in. Setting
    /// ``EnvironmentValues/flowLineSpacing`` is what makes a nested ``ForEach``
    /// or ``Group`` lay out as part of the flow.
    private func flowEnvironment(_ environment: EnvironmentValues) -> EnvironmentValues {
        environment
            .with(\.layoutOrientation, .horizontal)
            .with(\.layoutAlignment, .leading)
            .with(\.layoutSpacing, spacing)
            .with(\.usesZStackLayout, false)
            .with(\.flowLineSpacing, lineSpacing)
    }

    public func computeLayout<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        children: any ViewGraphNodeChildren,
        proposedSize: ProposedViewSize,
        environment: EnvironmentValues,
        backend: Backend
    ) -> ViewLayoutResult {
        LayoutSystem.computeFlowLayout(
            children: layoutableChildren(backend: backend, children: children),
            proposedSize: proposedSize,
            environment: flowEnvironment(environment)
        )
    }

    public func commit<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        children: any ViewGraphNodeChildren,
        layout: ViewLayoutResult,
        environment: EnvironmentValues,
        backend: Backend
    ) {
        LayoutSystem.commitFlowLayout(
            container: widget,
            children: layoutableChildren(backend: backend, children: children),
            layout: layout,
            environment: flowEnvironment(environment),
            backend: backend
        )
    }
}
