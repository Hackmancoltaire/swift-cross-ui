@_spi(Backends) import SwiftCrossUI
import UWP
import WinUI
import WindowsFoundation

// swiftlint:disable force_try
extension WinUIBackend: BackendFeatures.TextViews {
    public func size(
        of text: String,
        whenDisplayedIn widget: Widget,
        proposedWidth: Int?,
        proposedHeight: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        // Update the text view's environment and measure its desired line height
        updateTextView(measurementTextBlock, content: text, environment: environment)

        // Measure the text's size
        var size = Self.measure(
            measurementTextBlock,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight
        )

        var usedHeight = size.y
        let lineHeight = environment.resolvedFont.lineHeight

        if let lineLimitSettings = environment.lineLimitSettings {
            let height = Int(
                Double(max(lineLimitSettings.limit, 1)) * lineHeight
            )

            if height < usedHeight || lineLimitSettings.reservesSpace {
                usedHeight = height
            }
        }

        // Make sure the text doesn't get shorter than a single line of text even if
        // it's empty.
        size.y = max(usedHeight, Int(lineHeight))
        return size
    }

    private static func measure(
        _ textBlock: TextBlock,
        proposedWidth: Int?,
        proposedHeight: Int?
    ) -> SIMD2<Int> {
        let allocation = WindowsFoundation.Size(
            width: proposedWidth.map(Float.init) ?? .infinity,
            height: proposedHeight.map(Float.init) ?? .infinity
        )
        try! textBlock.measure(allocation)

        let computedSize = textBlock.desiredSize
        return SIMD2(
            Int(computedSize.width),
            Int(computedSize.height)
        )
    }

    public func createTextView() -> Widget {
        let textBlock = TextBlock()
        textBlock.textWrapping = .wrap
        textBlock.textTrimming = .characterEllipsis
        textBlock.lineStackingStrategy = .blockLineHeight
        return textBlock
    }

    public func updateTextView(
        _ textView: Widget,
        content: String,
        environment: EnvironmentValues
    ) {
        let block = textView as! TextBlock
        block.text = content
        block.isTextSelectionEnabled = environment.isTextSelectionEnabled
        // TODO: Font design handling (monospace vs normal)
        environment.apply(to: block)
    }

    public func createRichTextView() -> Widget {
        let textBlock = TextBlock()
        textBlock.textWrapping = .wrap
        textBlock.lineStackingStrategy = .blockLineHeight
        textBlock.isTextSelectionEnabled = false
        return textBlock
    }

    public func updateRichTextView(
        _ textView: Widget,
        runs: [RichTextRun],
        environment: EnvironmentValues,
        onLink: @escaping @Sendable @MainActor (Int) -> Void
    ) {
        Self.setInlines(of: textView as! TextBlock, to: runs, in: environment, onLink: onLink)
    }

    public func size(
        ofRichText runs: [RichTextRun],
        whenDisplayedIn widget: Widget,
        proposedWidth: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        let textBlock: TextBlock
        if let measurementRichTextBlock {
            textBlock = measurementRichTextBlock
        } else {
            textBlock = createRichTextView() as! TextBlock
            measurementRichTextBlock = textBlock
        }

        Self.setInlines(of: textBlock, to: runs, in: environment, onLink: nil)
        return Self.measure(textBlock, proposedWidth: proposedWidth, proposedHeight: nil)
    }

    /// Replaces a text block's inlines with the given runs.
    ///
    /// Each run becomes a `Run` with its own weight, style and color. Links
    /// are wrapped in a `Hyperlink` (without an underline and in the run's
    /// color, if it has one) whose click handler calls `onLink`.
    private static func setInlines(
        of textBlock: TextBlock,
        to runs: [RichTextRun],
        in environment: EnvironmentValues,
        onLink: (@Sendable @MainActor (Int) -> Void)?
    ) {
        environment.apply(to: textBlock)
        // The runs set their own style, so reset any italics applied above.
        textBlock.fontStyle = .normal

        let inlines = textBlock.inlines!
        inlines.clear()
        for run in runs {
            let inline = WinUI.Run()
            inline.text = run.text
            let font = run.resolveFont(in: environment)
            inline.fontWeight.weight = font.winUIFontWeight
            if font.isItalic {
                inline.fontStyle = .italic
            }
            let foreground = run.color.map { color in
                let brush = SolidColorBrush()
                brush.color = color.resolve(in: environment).uwpColor
                return brush
            }
            if let foreground {
                inline.foreground = foreground
            }

            guard let link = run.link else {
                inlines.append(inline)
                continue
            }

            let hyperlink = Hyperlink()
            hyperlink.underlineStyle = .none
            if let foreground {
                hyperlink.foreground = foreground
            }
            hyperlink.inlines.append(inline)
            if let onLink {
                hyperlink.click.addHandler { _, _ in
                    onLink(link)
                }
            }
            inlines.append(hyperlink)
        }
    }
}
