import CGtk
import Foundation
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

        let pango = Pango(for: widget)
        let (width, height) = pango.getTextSize(
            text,
            ellipsize: proposedHeight == nil ? .none : ellipsize,
            proposedWidth: proposedWidth.map(Double.init),
            proposedHeight: proposedHeight.map(Double.init)
        )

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

    public func createRichTextView() -> Widget {
        let label = CustomLabel(string: "")
        label.horizontalAlignment = .start
        label.wrap = true
        label.lineWrapMode = .wordCharacter
        label.ellipsize = .none
        label.xalign = 0.0
        label.yalign = 0.0
        label.selectable = false
        label.useMarkup = true
        return label
    }

    public func updateRichTextView(
        _ textView: Widget,
        runs: [RichTextRun],
        environment: EnvironmentValues,
        onLink: @escaping @Sendable @MainActor (Int) -> Void
    ) {
        let label = textView as! CustomLabel
        label.label = Self.markup(for: runs, in: environment, includeLinks: true)
        label.justify =
            switch environment.multilineTextAlignment {
                case .leading:
                    Justification.left
                case .center:
                    Justification.center
                case .trailing:
                    Justification.right
            }
        label.css.set(properties: Self.cssProperties(for: environment), clear: true)

        // A link's URI is its identifier. Returning true stops GTK from trying
        // to open the URI.
        label.activateLink = { _, uri in
            guard let link = Int(String(cString: uri)) else {
                return false
            }
            onLink(link)
            return true
        }
    }

    public func size(
        ofRichText runs: [RichTextRun],
        whenDisplayedIn widget: Widget,
        proposedWidth: Int?,
        environment: EnvironmentValues
    ) -> SIMD2<Int> {
        // The markup specifies the font, so the measurement doesn't depend on
        // the CSS of the widget that provides the Pango context.
        let (width, height) = Pango(for: measurementCustomLabel).getTextSize(
            Self.markup(for: runs, in: environment, includeLinks: false),
            ellipsize: .none,
            proposedWidth: proposedWidth.map(Double.init),
            proposedHeight: nil,
            isMarkup: true
        )
        return SIMD2(width, height)
    }

    /// Converts runs of rich text to Pango markup.
    ///
    /// The whole text is wrapped in a span with the environment's font, and
    /// each run in a span with its own weight, style and color.
    ///
    /// - Parameters:
    ///   - runs: The runs to convert.
    ///   - environment: The environment to resolve fonts and colors in.
    ///   - includeLinks: Whether to wrap links in `<a>` tags. `<a>` is
    ///     supported by `GtkLabel` but isn't part of Pango markup, so it must
    ///     be left out when measuring text with Pango directly.
    /// - Returns: The markup.
    static func markup(
        for runs: [RichTextRun],
        in environment: EnvironmentValues,
        includeLinks: Bool
    ) -> String {
        var content = ""
        for run in runs {
            let font = run.resolveFont(in: environment)
            var attributes = ["weight=\"\(fontWeightNumber(for: font.weight))\""]
            if font.isItalic {
                attributes.append("style=\"italic\"")
            }
            if let color = run.color?.resolve(in: environment) {
                attributes.append("foreground=\"\(markupColor(color))\"")
                if color.opacity < 1 {
                    let alpha = Int((max(0, color.opacity) * 100).rounded())
                    attributes.append("fgalpha=\"\(alpha)%\"")
                }
            }

            let spanAttributes = attributes.joined(separator: " ")
            var piece = "<span \(spanAttributes)>\(escapeMarkup(run.text))</span>"
            if includeLinks, let link = run.link {
                // GtkLabel underlines and recolors links, but links should keep
                // their run's look.
                piece = "<a href=\"\(link)\"><span underline=\"none\">\(piece)</span></a>"
            }
            content += piece
        }

        let font = environment.resolvedFont
        var fontDescription = "\(font.pointSize)px"
        switch font.design {
            case .monospaced:
                fontDescription = "monospace \(fontDescription)"
            case .default:
                break
        }
        return "<span font_desc=\"\(fontDescription)\">\(content)</span>"
    }

    /// Escapes text for use in Pango markup.
    static func escapeMarkup(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    /// Formats a color as a Pango markup color (`#rrggbb`).
    static func markupColor(_ color: SwiftCrossUI.Color.Resolved) -> String {
        func hex(_ component: Float) -> String {
            let value = Int((max(0, min(1, component)) * 255).rounded())
            let digits = String(value, radix: 16)
            return digits.count == 1 ? "0" + digits : digits
        }
        return "#\(hex(color.red))\(hex(color.green))\(hex(color.blue))"
    }
}
