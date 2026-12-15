import AppKit

/// A view that displays an attributed string, used for text views.
///
/// `NSTextField` re-resolves its cell's appearance (bezel configuration,
/// appearance, semantic context, etc.) whenever it or one of its ancestors is
/// added to or removed from a view hierarchy. SwiftCrossUI adds and removes
/// whole subtrees of views at a time, which made labels a significant part of
/// the cost of large view updates. This view draws its string directly
/// instead, using the same bounds and options as a label's cell.
///
/// When text selection is enabled, the view displays its text using a
/// selectable `NSTextField` subview instead, since drawing the string directly
/// doesn't support selection.
final class NSLabelView: NSView {
    /// The text to display.
    var attributedText = NSAttributedString() {
        didSet {
            guard attributedText != oldValue else {
                return
            }

            if let selectableField {
                selectableField.attributedStringValue = attributedText
            } else {
                needsDisplay = true
            }
            setAccessibilityValue(attributedText.string)
        }
    }

    /// Whether the text can be selected by the user.
    var isSelectable: Bool {
        get {
            selectableField != nil
        }
        set {
            guard newValue != isSelectable else {
                return
            }

            if newValue {
                let field = NSTextField(wrappingLabelWithString: "")
                // Somewhat unintuitively, this changes the behaviour of the text
                // field even though it's not editable. It prevents the text from
                // resetting to default styles when clicked.
                field.allowsEditingTextAttributes = true
                field.isSelectable = true
                field.cell?.truncatesLastVisibleLine = true
                field.attributedStringValue = attributedText
                field.frame = bounds
                field.autoresizingMask = [.width, .height]
                addSubview(field)
                selectableField = field
            } else {
                selectableField?.abortEditing()
                selectableField?.removeFromSuperview()
                selectableField = nil
            }
            // The text field provides its own accessibility element.
            setAccessibilityElement(!newValue)
            needsDisplay = true
        }
    }

    /// The text field used to display the text while it's selectable.
    private var selectableField: NSTextField?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool {
        true
    }

    override var isOpaque: Bool {
        false
    }

    /// SwiftCrossUI measures and sizes text views itself.
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard selectableField == nil else {
            return
        }

        attributedText.draw(
            with: bounds,
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
            context: nil
        )
    }
}
