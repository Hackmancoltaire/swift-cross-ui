import AppKit

/// A non-editable view that draws an attributed string and calls a handler
/// when a link in it is clicked.
///
/// Used for ``RichText``. A plain `NSView` is used instead of an `NSTextView`
/// because rich text views don't support selection, and a text view would
/// take clicks meant for views underneath the text. Clicks only hit this view
/// when they land on a link.
final class NSRichTextView: NSView {
    /// The attribute that marks the runs that are links. Its value is the
    /// run's link identifier (an `Int`).
    static let linkAttribute = NSAttributedString.Key("SwiftCrossUIRichTextLink")

    /// Called with a link's identifier when the link is clicked.
    var onLink: (@MainActor (Int) -> Void)?

    /// The text to draw.
    var attributedText = NSAttributedString() {
        didSet {
            guard attributedText != oldValue else {
                return
            }
            textLayout = nil
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
            setAccessibilityValue(attributedText.string)
        }
    }

    /// The text laid out at the view's width, used to find the link at a point.
    /// Created lazily and discarded when the text or width changes.
    private var textLayout: (NSLayoutManager, NSTextContainer, NSTextStorage)?

    override init(frame: NSRect) {
        super.init(frame: frame)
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

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size {
            textLayout = nil
        }
        super.setFrameSize(newSize)
        window?.invalidateCursorRects(for: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: bounds).addClip()
        attributedText.draw(with: bounds, options: [.usesLineFragmentOrigin], context: nil)
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Lays the text out at the view's width (if not already laid out).
    private func laidOutText() -> (NSLayoutManager, NSTextContainer) {
        if let textLayout {
            return (textLayout.0, textLayout.1)
        }

        let storage = NSTextStorage(attributedString: attributedText)
        let layoutManager = NSLayoutManager()
        let container = NSTextContainer(
            size: NSSize(width: bounds.width, height: .greatestFiniteMagnitude)
        )
        // Match NSAttributedString.draw(with:options:context:), which doesn't
        // pad lines.
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        storage.addLayoutManager(layoutManager)
        layoutManager.ensureLayout(for: container)

        textLayout = (layoutManager, container, storage)
        return (layoutManager, container)
    }

    /// Gets the identifier of the link at the given point (in the view's
    /// coordinate space), if any.
    private func link(at point: NSPoint) -> Int? {
        let (layoutManager, container) = laidOutText()
        var fraction: CGFloat = 0
        let glyph = layoutManager.glyphIndex(
            for: point,
            in: container,
            fractionOfDistanceThroughGlyph: &fraction
        )
        guard glyph < layoutManager.numberOfGlyphs else {
            return nil
        }

        // glyphIndex(for:in:) returns the nearest glyph, so check that the
        // point is actually on it.
        let glyphRect = layoutManager.boundingRect(
            forGlyphRange: NSRange(location: glyph, length: 1),
            in: container
        )
        guard glyphRect.contains(point) else {
            return nil
        }

        let characterIndex = layoutManager.characterIndexForGlyph(at: glyph)
        guard characterIndex < attributedText.length else {
            return nil
        }
        return attributedText.attribute(
            Self.linkAttribute,
            at: characterIndex,
            effectiveRange: nil
        ) as? Int
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Only take clicks on links, so that clicks elsewhere reach the views
        // underneath the text.
        guard let superview, frame.contains(point) else {
            return nil
        }
        return link(at: convert(point, from: superview)) == nil ? nil : self
    }

    override func mouseDown(with event: NSEvent) {
        guard let link = link(at: convert(event.locationInWindow, from: nil)) else {
            super.mouseDown(with: event)
            return
        }
        onLink?(link)
    }

    override func resetCursorRects() {
        let (layoutManager, container) = laidOutText()
        let range = NSRange(location: 0, length: attributedText.length)
        attributedText.enumerateAttribute(Self.linkAttribute, in: range) { value, range, _ in
            guard value != nil else {
                return
            }
            let glyphRange = layoutManager.glyphRange(
                forCharacterRange: range,
                actualCharacterRange: nil
            )
            layoutManager.enumerateEnclosingRects(
                forGlyphRange: glyphRange,
                withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                in: container
            ) { rect, _ in
                self.addCursorRect(rect, cursor: .pointingHand)
            }
        }
    }
}
