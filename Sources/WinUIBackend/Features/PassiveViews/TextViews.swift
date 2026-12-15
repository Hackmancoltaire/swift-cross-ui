@_spi(Backends) import SwiftCrossUI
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
        var size = measureText(
            text,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight,
            environment: environment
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

    /// A key for ``textMeasurements``. Contains every input that affects the
    /// result of ``measureText(_:proposedWidth:proposedHeight:environment:)``.
    private struct TextMeasurementKey: Hashable {
        var text: String
        var proposedWidth: Int?
        var proposedHeight: Int?
        var font: SwiftCrossUI.Font.Resolved
        var alignment: SwiftCrossUI.HorizontalAlignment
    }

    /// The maximum number of text measurements to cache before clearing the
    /// cache.
    private static let maximumCachedTextMeasurements = 20_000

    /// Cached text measurements.
    private static var textMeasurements: [TextMeasurementKey: SIMD2<Int>] = [:]

    /// Measures the given text using ``measurementTextBlock``.
    ///
    /// Each measurement takes several WinRT calls, a single layout pass often
    /// measures the same text multiple times with different proposals, and
    /// every view update lays the text out again, so measurements are cached.
    /// The cache gets cleared once it contains ``maximumCachedTextMeasurements``
    /// entries to bound its memory usage.
    private func measureText(
        _ text: String,
        proposedWidth: Int?,
        proposedHeight: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        let key = TextMeasurementKey(
            text: text,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight,
            font: environment.resolvedFont,
            alignment: environment.multilineTextAlignment
        )
        if let size = Self.textMeasurements[key] {
            return size
        }

        // Update the text view's environment and measure its desired line height
        updateTextView(measurementTextBlock, content: text, environment: environment)

        // Measure the text's size
        let size = Self.measure(
            measurementTextBlock,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight
        )

        if Self.textMeasurements.count >= Self.maximumCachedTextMeasurements {
            Self.textMeasurements.removeAll(keepingCapacity: true)
        }
        Self.textMeasurements[key] = size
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
}
