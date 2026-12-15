import AppKit
@_spi(Backends) import SwiftCrossUI

extension AppKitBackend: BackendFeatures.TextViews {
    public func size(
        of text: String,
        whenDisplayedIn widget: Widget,
        proposedWidth: Int?,
        proposedHeight: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        let rect = Self.boundingRect(
            of: text,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight,
            environment: environment
        )

        var height = rect.size.height

        if let lineLimitSettings = environment.lineLimitSettings {
            let limitedHeight =
                Double(max(lineLimitSettings.limit, 1)) * environment.resolvedFont.lineHeight

            if limitedHeight < height || lineLimitSettings.reservesSpace {
                height = limitedHeight
            }
        }

        return SIMD2(
            Int(rect.size.width.rounded(.awayFromZero)),
            Int(height.rounded(.awayFromZero))
        )
    }

    /// A key for ``textMeasurements``. Contains every input that affects the
    /// result of ``boundingRect(of:proposedWidth:proposedHeight:environment:)``.
    private struct TextMeasurementKey: Hashable {
        var text: String
        var proposedWidth: Int?
        var proposedHeight: Int?
        var font: Font.Resolved
        var alignment: HorizontalAlignment
    }

    /// The maximum number of text measurements to cache before clearing the
    /// cache.
    private static let maximumCachedTextMeasurements = 20_000

    /// Cached text measurements.
    private static var textMeasurements: [TextMeasurementKey: NSRect] = [:]

    /// Measures the bounding rect of the given text when laid out within the
    /// proposed size.
    ///
    /// A single layout pass often measures the same text multiple times with
    /// different proposals, and every view update lays the text out again, so
    /// measurements are cached. The cache gets cleared once it contains
    /// ``maximumCachedTextMeasurements`` entries to bound its memory usage.
    private static func boundingRect(
        of text: String,
        proposedWidth: Int?,
        proposedHeight: Int?,
        environment: EnvironmentValues
    ) -> NSRect {
        let key = TextMeasurementKey(
            text: text,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight,
            font: environment.resolvedFont,
            alignment: environment.multilineTextAlignment
        )
        if let rect = textMeasurements[key] {
            return rect
        }

        let proposedSize = NSSize(
            width: proposedWidth.map(Double.init) ?? .greatestFiniteMagnitude,
            height: proposedHeight.map(Double.init) ?? .greatestFiniteMagnitude
        )
        let rect = NSString(string: text).boundingRect(
            with: proposedSize,
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
            attributes: attributes(forTextIn: environment)
        )

        if textMeasurements.count >= maximumCachedTextMeasurements {
            textMeasurements.removeAll(keepingCapacity: true)
        }
        textMeasurements[key] = rect
        return rect
    }

    public func createTextView() -> Widget {
        let field = NSLabelTextField(wrappingLabelWithString: "")
        // Somewhat unintuitively, this changes the behaviour of the text field even
        // though it's not editable. It prevents the text from resetting to default
        // styles when clicked (yeah that happens...)
        field.allowsEditingTextAttributes = true
        field.isSelectable = false
        field.cell?.truncatesLastVisibleLine = true
        return field
    }

    public func updateTextView(
        _ textView: Widget,
        content: String,
        environment: EnvironmentValues
    ) {
        let field = textView as! NSTextField
        field.attributedStringValue = Self.attributedString(for: content, in: environment)
        if field.isSelectable && !environment.isTextSelectionEnabled {
            field.abortEditing()
        }
        field.isSelectable = environment.isTextSelectionEnabled
    }

    static func attributedString(
        for text: String,
        in environment: EnvironmentValues,
        useTextColor: Bool = false
    ) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: attributes(forTextIn: environment, useTextColor: useTextColor)
        )
    }

    private static func attributes(
        forTextIn environment: EnvironmentValues,
        useTextColor: Bool = false
    ) -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment =
            switch environment.multilineTextAlignment {
                case .leading:
                    .left
                case .center:
                    .center
                case .trailing:
                    .right
            }

        let resolvedFont = environment.resolvedFont

        // This is definitely what these properties were intended for
        paragraphStyle.minimumLineHeight = CGFloat(resolvedFont.lineHeight)
        paragraphStyle.maximumLineHeight = CGFloat(resolvedFont.lineHeight)
        paragraphStyle.lineSpacing = 0

        let foregroundColor: NSColor
        if useTextColor,
           environment.suggestedForegroundColor
           == environment.colorScheme.defaultForegroundColor
        {
            foregroundColor = NSColor.textColor
        } else {
            foregroundColor = vibrancyOverridingColor(
                for: environment.suggestedForegroundColor.resolve(in: environment)
            )
        }

        return [
            .foregroundColor: foregroundColor,
            .font: font(for: resolvedFont),
            .paragraphStyle: paragraphStyle,
        ]
    }

    /// The maximum number of colors to cache in ``textColors`` before clearing
    /// the cache.
    private static let maximumCachedTextColors = 1_000

    /// Cached text colors, keyed by the color they display.
    private static var textColors: [Color.Resolved: NSColor] = [:]

    /// Gets a color that displays `color` without vibrancy changes.
    ///
    /// ``NSColor/overridingVibrancy(with:)`` creates a new dynamic color each
    /// time, and dynamic colors only compare equal to themselves. Creating a
    /// new color for each attributed string made otherwise identical strings
    /// unequal, which defeated AppKit's internal text measurement cache, so
    /// colors are reused instead.
    private static func vibrancyOverridingColor(for color: Color.Resolved) -> NSColor {
        if let nsColor = textColors[color] {
            return nsColor
        }

        let nsColor = NSColor.overridingVibrancy(with: color.nsColor)
        if textColors.count >= maximumCachedTextColors {
            textColors.removeAll(keepingCapacity: true)
        }
        textColors[color] = nsColor
        return nsColor
    }

    static func font(for font: Font.Resolved) -> NSFont {
        let size = CGFloat(font.pointSize)
        let weight = weight(for: font.weight)

        let nsFont: NSFont
        switch font.identifier.kind {
            case .system:
                switch font.design {
                    case .default:
                        nsFont = NSFont.systemFont(ofSize: size, weight: weight)
                    case .monospaced:
                        nsFont = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
                }
        }

        if font.isItalic {
            return NSFontManager.shared.convert(nsFont, toHaveTrait: .italicFontMask)
        } else {
            return nsFont
        }
    }

    static func weight(for weight: Font.Weight) -> NSFont.Weight {
        switch weight {
            case .thin:
                .thin
            case .ultraLight:
                .ultraLight
            case .light:
                .light
            case .regular:
                .regular
            case .medium:
                .medium
            case .semibold:
                .semibold
            case .bold:
                .bold
            case .black:
                .black
            case .heavy:
                .heavy
        }
    }
}

extension NSColor {
    /// Makes AppKit not apply vibrancy changes to the given color.
    static func overridingVibrancy(with color: NSColor) -> NSColor {
        NSColor(name: nil) { _ in
            color
        }
    }
}
