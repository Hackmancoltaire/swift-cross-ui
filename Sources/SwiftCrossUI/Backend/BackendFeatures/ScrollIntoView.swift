extension BackendFeatures {
    /// Backend methods for scrolling a widget into view.
    ///
    /// These are used by ``View/scrollIntoView(token:)``.
    @MainActor
    public protocol ScrollIntoView: Core {
        /// Scrolls the nearest scroll container enclosing a widget so that the
        /// widget's top edge is shown near the top of the container's visible
        /// area.
        ///
        /// This gets called while the view graph is being updated, before the
        /// widget has necessarily been given its final position. Implementations
        /// should therefore defer scrolling until the current update has been
        /// applied (e.g. until the next iteration of the main loop).
        ///
        /// If the widget isn't inside a scroll container, this method should do
        /// nothing.
        ///
        /// - Parameter widget: The widget to scroll into view.
        func scrollIntoView(_ widget: Widget)
    }
}
