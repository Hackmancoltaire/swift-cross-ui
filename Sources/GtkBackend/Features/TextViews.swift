import CGtk
import Gtk
@_spi(Backends) import SwiftCrossUI

extension GtkBackend: BackendFeatures.TextViews {
    public func size(
        of text: String,
        whenDisplayedIn widget: Widget,
        proposedWidth: Int?,
        proposedHeight: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        let ellipsize: EllipsizeMode
        if let widget = widget as? CustomLabel {
            ellipsize = widget.ellipsize
        } else if widget as? TextView != nil {
            // We don't ellipsize multi-line text editors
            ellipsize = .none
        } else {
            logger.warning(
                "\(#function) called with unexpected widget type \(type(of: widget))"
            )
            ellipsize = .none
        }

        let size = Self.measure(
            text,
            in: widget,
            ellipsize: proposedHeight == nil ? .none : ellipsize,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight,
            environment: environment
        )
        let width = size.x
        let height = size.y

        var imposedHeight = height

        if let lineLimitSettings = environment.lineLimitSettings {
            let multilineString = [String](repeating: "a", count: lineLimitSettings.limit)
                .joined(separator: "\n")
            updateTextView(
                measurementCustomLabel,
                content: "",
                environment: environment
            )

            let pango = Pango(for: measurementCustomLabel)

            let (_, heightLimit) = pango.getTextSize(
                multilineString,
                ellipsize: .none,
                proposedWidth: nil,
                proposedHeight: nil
            )

            if heightLimit < imposedHeight || lineLimitSettings.reservesSpace {
                imposedHeight = heightLimit
            }
        }

        return SIMD2(width, imposedHeight)
    }

    /// A key for ``textMeasurements``. Contains every input that affects the
    /// result of ``measure(_:in:ellipsize:proposedWidth:proposedHeight:environment:)``.
    private struct TextMeasurementKey: Hashable {
        var text: String
        var proposedWidth: Int?
        var proposedHeight: Int?
        var font: Font.Resolved
        var alignment: HorizontalAlignment
        var ellipsize: EllipsizeMode
        var isTextEditor: Bool
    }

    /// The maximum number of text measurements to cache before clearing the
    /// cache.
    private static let maximumCachedTextMeasurements = 20_000

    /// Cached text measurements.
    private static var textMeasurements: [TextMeasurementKey: SIMD2<Int>] = [:]

    /// Measures the given text with the widget's Pango context.
    ///
    /// A single layout pass often measures the same text multiple times with
    /// different proposals, and every view update lays the text out again, so
    /// measurements are cached. The widget's font comes from the same
    /// environment (see ``updateTextView(_:content:environment:)``), so the
    /// resolved font identifies it. The cache gets cleared once it contains
    /// ``maximumCachedTextMeasurements`` entries to bound its memory usage.
    private static func measure(
        _ text: String,
        in widget: Widget,
        ellipsize: EllipsizeMode,
        proposedWidth: Int?,
        proposedHeight: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        let key = TextMeasurementKey(
            text: text,
            proposedWidth: proposedWidth,
            proposedHeight: proposedHeight,
            font: environment.resolvedFont,
            alignment: environment.multilineTextAlignment,
            ellipsize: ellipsize,
            isTextEditor: widget is TextView
        )
        if let size = textMeasurements[key] {
            return size
        }

        let pango = Pango(for: widget)
        let (width, height) = pango.getTextSize(
            text,
            ellipsize: ellipsize,
            proposedWidth: proposedWidth.map(Double.init),
            proposedHeight: proposedHeight.map(Double.init)
        )
        let size = SIMD2(width, height)

        if textMeasurements.count >= maximumCachedTextMeasurements {
            textMeasurements.removeAll(keepingCapacity: true)
        }
        textMeasurements[key] = size
        return size
    }

    public func createTextView() -> Widget {
        let textView = CustomLabel(string: "")
        textView.horizontalAlignment = .start
        textView.wrap = true
        textView.lineWrapMode = .wordCharacter
        textView.ellipsize = .end
        textView.yalign = 0.0
        return textView
    }

    public func updateTextView(
        _ textView: Widget,
        content: String,
        environment: EnvironmentValues
    ) {
        let textView = textView as! CustomLabel
        textView.label = content
        textView.justify =
            switch environment.multilineTextAlignment {
                case .leading:
                    Justification.left
                case .center:
                    Justification.center
                case .trailing:
                    Justification.right
            }

        textView.selectable = environment.isTextSelectionEnabled
        textView.css.set(properties: Self.cssProperties(for: environment), clear: true)
    }
}
