import AppKit
@_spi(Backends) import SwiftCrossUI

extension AppKitBackend: BackendFeatures.ScrollIntoView {
    public func scrollIntoView(_ widget: Widget) {
        // Wait until the widget has been positioned by the current update.
        DispatchQueue.main.async { [weak widget] in
            guard let widget, let scrollView = widget.enclosingScrollView else {
                return
            }

            // Ask AppKit to make a rect as tall as the visible area visible,
            // starting a small margin above the widget's top edge. AppKit
            // scrolls as little as possible to reveal the rect, which leaves
            // the widget's top edge near the top of the visible area.
            let visibleHeight = scrollView.contentView.bounds.height
            let margin = 12.0
            let y =
                if widget.isFlipped {
                    -margin
                } else {
                    widget.bounds.maxY + margin - visibleHeight
                }
            widget.scrollToVisible(
                NSRect(x: 0, y: y, width: widget.bounds.width, height: visibleHeight)
            )
        }
    }
}
