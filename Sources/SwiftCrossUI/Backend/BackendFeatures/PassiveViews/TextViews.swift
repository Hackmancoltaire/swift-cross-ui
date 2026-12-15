extension BackendFeatures {
    /// Backend methods for text rendering.
    ///
    /// These are used by ``Text``, and occasionally other features as well.
    @MainActor
    public protocol TextViews: Core {
        /// Resolves the given text style to concrete font properties.
        ///
        /// This method doesn't take ``EnvironmentValues`` because its result
        /// should be consistent when given the same text style twice. Font
        /// modifiers take effect later in the font resolution process.
        ///
        /// A default implementation is provided. It uses the backend's reported
        /// device class and looks up the text style in a lookup table derived
        /// from Apple's typography guidelines.
        ///
        /// - SeeAlso: ``Font/TextStyle/resolve(for:)``
        ///
        /// - Parameter textStyle: The text style to resolve.
        /// - Returns: The resolved text style.
        func resolveTextStyle(_ textStyle: Font.TextStyle) -> Font.TextStyle.Resolved

        /// Gets the size that the given text would have if it were laid out while
        /// attempting to stay within the proposed frame.
        ///
        /// The size returned by this function will be upheld by the layout system;
        /// child views always get the final say on their own size, parents just
        /// choose how the children get laid out. The given text should be
        /// truncated/ellipsized to fit within the proposal if possible.
        ///
        /// SwiftCrossUI will never supply zero as the proposed width or height,
        /// because some UI frameworks handle that in special ways.
        ///
        /// Most backends only use the proposed width and ignore the proposed height.
        ///
        /// Used by both ``Text`` and ``TextEditor``.
        ///
        /// - Parameters:
        ///   - text: The text to get the size of.
        ///   - widget: The target widget. Some backends (such as GTK) require a
        ///     reference to the target widget to get a text layout context.
        ///   - proposedWidth: The proposed width of the text. If `nil`, the text
        ///     should take up as much height as necessary to respect the proposed
        ///     width without getting ellipsized.
        ///   - proposedHeight: The proposed height of the text.
        ///   - environment: The current environment.
        /// - Returns: The size of `text` if it were laid out while attempting to
        ///   stay within `proposedFrame`.
        func size(
            of text: String,
            whenDisplayedIn widget: Widget,
            proposedWidth: Int?,
            proposedHeight: Int?,
            environment: EnvironmentValues
        ) -> SIMD2<Int>

        /// Creates a non-editable text view with optional text wrapping.
        ///
        /// Predominantly used by ``Text``.
        ///
        /// The returned widget should truncate and ellipsize its content when
        /// given a size which isn't big enough to fit the full content, as per
        /// ``size(of:whenDisplayedIn:proposedWidth:proposedHeight:environment:)``.
        ///
        /// - Returns: A text view.
        func createTextView() -> Widget

        /// Sets the content and wrapping mode of a non-editable text view.
        ///
        /// - Parameters:
        ///   - textView: The text view.
        ///   - content: The text view's content.
        ///   - environment: The current environment.
        func updateTextView(
            _ textView: Widget,
            content: String,
            environment: EnvironmentValues
        )

        /// Creates a non-editable, wrapping text view for runs of styled text.
        ///
        /// Used by ``RichText``. Unlike text views created by
        /// ``createTextView()``, rich text views don't truncate their content.
        ///
        /// A default implementation is provided. It creates a plain text view
        /// with ``createTextView()``.
        ///
        /// - Returns: A rich text view.
        func createRichTextView() -> Widget

        /// Sets the runs of a rich text view.
        ///
        /// Each run should be displayed in the environment's font, made bold
        /// and/or italic as specified by the run (see
        /// ``RichTextRun/resolveFont(in:)``), and in the run's color (or the
        /// environment's foreground color if the run has none). A click on a
        /// run with a ``RichTextRun/link`` should call `onLink` with the link.
        /// Backends are free to choose how links look, but should keep the
        /// run's color.
        ///
        /// A default implementation is provided. It displays the runs' text
        /// with ``updateTextView(_:content:environment:)``, without styles or
        /// links.
        ///
        /// - Parameters:
        ///   - textView: The rich text view.
        ///   - runs: The runs to display, in order.
        ///   - environment: The current environment.
        ///   - onLink: Called with a run's link when the run is clicked.
        func updateRichTextView(
            _ textView: Widget,
            runs: [RichTextRun],
            environment: EnvironmentValues,
            onLink: @escaping @Sendable @MainActor (Int) -> Void
        )

        /// Gets the size that the given runs would take up when displayed in a
        /// rich text view, wrapped at the proposed width.
        ///
        /// A default implementation is provided. It measures the runs' text
        /// with ``size(of:whenDisplayedIn:proposedWidth:proposedHeight:environment:)``.
        ///
        /// - Parameters:
        ///   - runs: The runs to measure.
        ///   - widget: The target widget (a rich text view).
        ///   - proposedWidth: The width to wrap the text at. If `nil`, the
        ///     text should only be broken at explicit line breaks.
        ///   - environment: The current environment.
        /// - Returns: The size of the wrapped text.
        func size(
            ofRichText runs: [RichTextRun],
            whenDisplayedIn widget: Widget,
            proposedWidth: Int?,
            environment: EnvironmentValues
        ) -> SIMD2<Int>
    }
}

// MARK: Default Implementations

extension BackendFeatures.TextViews {
    public func resolveTextStyle(
        _ textStyle: Font.TextStyle
    ) -> Font.TextStyle.Resolved {
        textStyle.resolve(for: deviceClass)
    }
}

extension BackendFeatures.TextViews {
    public func createRichTextView() -> Widget {
        createTextView()
    }

    public func updateRichTextView(
        _ textView: Widget,
        runs: [RichTextRun],
        environment: EnvironmentValues,
        onLink: @escaping @Sendable @MainActor (Int) -> Void
    ) {
        updateTextView(
            textView,
            content: runs.map(\.text).joined(),
            environment: environment
        )
    }

    public func size(
        ofRichText runs: [RichTextRun],
        whenDisplayedIn widget: Widget,
        proposedWidth: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        size(
            of: runs.map(\.text).joined(),
            whenDisplayedIn: widget,
            proposedWidth: proposedWidth,
            proposedHeight: nil,
            environment: environment
        )
    }
}
