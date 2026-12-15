import AppKit

/// A container view that never hit-tests itself; only its subviews can receive
/// mouse events.
///
/// A plain `NSView` returns itself from `hitTest(_:)` for any point within its
/// bounds, so a layout container (stack, padding, frame, etc.) that overlaps a
/// sibling would swallow clicks meant for that sibling even where the container
/// has no content of its own.
final class NSPassThroughContainerView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hitView = super.hitTest(point)
        return hitView === self ? nil : hitView
    }
}
