extension View {
    /// Scrolls the nearest enclosing ``ScrollView`` so that this view is shown
    /// at the top of its visible area whenever `token` changes to a new
    /// non-`nil` value.
    ///
    /// This is useful for revealing a view in response to an event, such as
    /// the user selecting the item that the view represents elsewhere in the
    /// UI. Pass the selected item's identifier as `token`, or `nil` when the
    /// view shouldn't be scrolled to.
    ///
    /// The view is also scrolled into view when it first appears if `token`
    /// is non-`nil` at that point.
    ///
    /// Only scrolling along the vertical axis is supported. Backends that
    /// don't support scrolling views into view ignore this modifier.
    ///
    /// - Parameter token: A value that triggers scrolling whenever it changes
    ///   to a new non-`nil` value.
    /// - Returns: A view that scrolls itself into view when `token` changes.
    public func scrollIntoView<Token: Equatable>(token: Token?) -> some View {
        ScrollIntoViewModifier(body: TupleView1(self), token: token)
    }
}

struct ScrollIntoViewModifier<Token: Equatable, Content: View>: View {
    // We only use @State here to persist the value between updates.
    @State var previousToken: Token?

    var body: TupleView1<Content>
    var token: Token?

    func commit<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        children: any ViewGraphNodeChildren,
        layout: ViewLayoutResult,
        environment: EnvironmentValues,
        backend: Backend
    ) {
        defaultCommit(
            widget,
            children: children,
            layout: layout,
            environment: environment,
            backend: backend
        )

        guard let token, token != previousToken else {
            return
        }
        previousToken = token

        if let backend = backend as? any BackendFeatures.ScrollIntoView {
            scrollIntoView(AnyWidget(widget), backend: backend)
        } else {
            logger.warnOnce("\(Backend.self) doesn't support scrolling views into view.")
        }
    }

    func scrollIntoView<Backend: BackendFeatures.ScrollIntoView>(
        _ widget: AnyWidget,
        backend: Backend
    ) {
        backend.scrollIntoView(widget.into())
    }
}
