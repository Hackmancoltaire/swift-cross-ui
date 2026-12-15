/// A view that displays a paragraph of styled text, some of which may be
/// clickable links.
///
/// The text is made up of runs (see ``RichTextRun``), each with its own weight,
/// slant and color. The text is wrapped at the proposed width and, unlike
/// ``Text``, is never truncated: it takes as much height as it needs. A rich
/// text view is as wide as its longest line.
///
/// Backends display rich text with their native text views. Backends that
/// don't support rich text display the runs as plain text, without styles or
/// links.
///
/// ```swift
/// RichText([
///     RichTextRun("Read the "),
///     RichTextRun("documentation", color: .blue, link: 0),
///     RichTextRun(" for "),
///     RichTextRun("more", isItalic: true),
///     RichTextRun(" details."),
/// ]) { link in
///     print("Clicked link \(link)")
/// }
/// ```
public struct RichText: Sendable {
    /// The runs of text to display.
    public var runs: [RichTextRun]
    /// Called with a run's ``RichTextRun/link`` when the run is clicked.
    var onLink: @Sendable @MainActor (Int) -> Void

    /// Creates a rich text view.
    ///
    /// - Parameters:
    ///   - runs: The runs of text to display, in order.
    ///   - onLink: Called with a run's ``RichTextRun/link`` when the run is
    ///     clicked.
    public init(
        _ runs: [RichTextRun],
        onLink: @escaping @Sendable @MainActor (Int) -> Void = { _ in }
    ) {
        self.runs = runs
        self.onLink = onLink
    }
}

extension RichText: View {}

extension RichText: ElementaryView {
    public func asWidget<Backend: BaseAppBackend>(
        backend: Backend
    ) -> Backend.Widget {
        backend.createRichTextView()
    }

    public func computeLayout<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        proposedSize: ProposedViewSize,
        environment: EnvironmentValues,
        backend: Backend
    ) -> ViewLayoutResult {
        // As with Text, backends may rely on the widget's content when
        // measuring it, so the widget is updated even in dry runs.
        backend.updateRichTextView(
            widget,
            runs: runs,
            environment: environment,
            onLink: onLink
        )

        // As with Text, we never propose zero (or infinity) to the backend.
        let proposedWidth = proposedSize.width.flatMap {
            $0 == .infinity ? nil : $0
        }.map(LayoutSystem.roundSize).map { max(1, $0) }

        let size = backend.size(
            ofRichText: runs,
            whenDisplayedIn: widget,
            proposedWidth: proposedWidth,
            environment: environment
        )

        return ViewLayoutResult.leafView(size: ViewSize(size))
    }

    public func commit<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        layout: ViewLayoutResult,
        environment: EnvironmentValues,
        backend: Backend
    ) {
        backend.setSize(of: widget, to: layout.size.vector)
    }
}
