/// A run of styled text in a ``RichText`` view.
///
/// Runs are displayed one after another without any separator, so spaces
/// between words in different runs must be included in the runs' text.
public struct RichTextRun: Hashable, Sendable {
    /// The run's text.
    public var text: String
    /// Whether the run is displayed in a bold weight.
    public var isBold: Bool
    /// Whether the run is italicized.
    public var isItalic: Bool
    /// The run's color. If `nil`, the environment's foreground color is used.
    public var color: Color?
    /// An identifier passed to the ``RichText`` view's link handler when the
    /// run is clicked. If `nil`, the run isn't a link.
    public var link: Int?

    /// Creates a run of styled text.
    ///
    /// - Parameters:
    ///   - text: The run's text.
    ///   - isBold: Whether the run is displayed in a bold weight.
    ///   - isItalic: Whether the run is italicized.
    ///   - color: The run's color. If `nil`, the environment's foreground
    ///     color is used.
    ///   - link: An identifier passed to the ``RichText`` view's link handler
    ///     when the run is clicked. If `nil`, the run isn't a link.
    public init(
        _ text: String,
        isBold: Bool = false,
        isItalic: Bool = false,
        color: Color? = nil,
        link: Int? = nil
    ) {
        self.text = text
        self.isBold = isBold
        self.isItalic = isItalic
        self.color = color
        self.link = link
    }

    /// Resolves the font that the run is displayed in: the environment's
    /// font, made bold and italic as the run requires.
    ///
    /// - Parameter environment: The environment to resolve the font in.
    /// - Returns: The run's resolved font.
    @MainActor
    @_spi(Backends) public func resolveFont(in environment: EnvironmentValues) -> Font.Resolved {
        var font = environment.resolvedFont
        if isBold {
            font.weight = .bold
        }
        if isItalic {
            font.isItalic = true
        }
        return font
    }
}
