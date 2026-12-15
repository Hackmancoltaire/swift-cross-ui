import AppKit

final class NSCustomTapGestureTarget: NSView {
    var leftClickHandler: (() -> Void)? {
        didSet {
            if leftClickHandler != nil && leftClickRecognizer == nil {
                let gestureRecognizer = PressReportingClickGestureRecognizer(
                    target: self,
                    action: #selector(leftClick)
                )
                gestureRecognizer.pressChangeHandler = { [weak self] isPressed in
                    self?.pressHandler?(isPressed)
                }
                addGestureRecognizer(gestureRecognizer)
                leftClickRecognizer = gestureRecognizer
            } else if leftClickHandler == nil, let leftClickRecognizer {
                // End any press in progress, since the recognizer is about to
                // stop reporting presses.
                leftClickRecognizer.pressChangeHandler = nil
                if leftClickRecognizer.isPressed {
                    pressHandler?(false)
                }
                removeGestureRecognizer(leftClickRecognizer)
                self.leftClickRecognizer = nil
            }
        }
    }

    var rightClickHandler: (() -> Void)? {
        didSet {
            if rightClickHandler != nil && rightClickRecognizer == nil {
                let gestureRecognizer = NSClickGestureRecognizer(
                    target: self,
                    action: #selector(rightClick)
                )
                gestureRecognizer.buttonMask = 1 << 1
                addGestureRecognizer(gestureRecognizer)
                rightClickRecognizer = gestureRecognizer
            } else if rightClickHandler == nil, let rightClickRecognizer {
                removeGestureRecognizer(rightClickRecognizer)
                self.rightClickRecognizer = nil
            }
        }
    }

    var longPressHandler: (() -> Void)? {
        didSet {
            if longPressHandler != nil && longPressRecognizer == nil {
                let gestureRecognizer = NSPressGestureRecognizer(
                    target: self,
                    action: #selector(longPress)
                )
                // Both GTK and UIKit default to half a second for long presses
                gestureRecognizer.minimumPressDuration = 0.5
                addGestureRecognizer(gestureRecognizer)
                longPressRecognizer = gestureRecognizer
            } else if longPressHandler == nil, let longPressRecognizer {
                removeGestureRecognizer(longPressRecognizer)
                self.longPressRecognizer = nil
            }
        }
    }

    /// Called when the pressed state of the primary click changes.
    var pressHandler: ((Bool) -> Void)? {
        didSet {
            // End any press in progress when presses stop being reported.
            if pressHandler == nil, leftClickRecognizer?.isPressed == true {
                oldValue?(false)
            }
        }
    }

    private var leftClickRecognizer: PressReportingClickGestureRecognizer?
    private var rightClickRecognizer: NSClickGestureRecognizer?
    private var longPressRecognizer: NSPressGestureRecognizer?

    @objc
    func leftClick() {
        leftClickHandler?()
    }

    @objc
    func rightClick() {
        rightClickHandler?()
    }

    @objc
    func longPress(sender: NSPressGestureRecognizer) {
        // GTK emits the event once as soon as the gesture is recognized.
        // AppKit emits it twice, once when it's recognized and once when you release the mouse button.
        // For consistency, ignore the second event.
        if sender.state != .ended {
            longPressHandler?()
        }
    }
}

/// A click gesture recognizer that also reports whether its view is currently
/// being pressed.
///
/// The click itself is recognized exactly as it is by `NSClickGestureRecognizer`
/// (when the mouse button is released). The view is reported as pressed when the
/// mouse button goes down over it, and as unpressed when the button is released,
/// when the mouse is dragged outside of the view (it's reported as pressed again
/// if dragged back in while the click can still be recognized), or when the
/// recognizer fails or gets reset.
final class PressReportingClickGestureRecognizer: NSClickGestureRecognizer {
    /// Called whenever ``isPressed`` changes.
    var pressChangeHandler: ((Bool) -> Void)?

    /// Whether the view is currently being pressed.
    private(set) var isPressed = false

    /// Whether the gesture can still be recognized as a click.
    private var canStillClick: Bool {
        state == .possible || state == .began || state == .changed
    }

    private func setPressed(_ isPressed: Bool) {
        guard isPressed != self.isPressed else {
            return
        }
        self.isPressed = isPressed
        pressChangeHandler?(isPressed)
    }

    private func isInsideView(_ event: NSEvent) -> Bool {
        guard let view else {
            return false
        }
        return view.bounds.contains(view.convert(event.locationInWindow, from: nil))
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        if event.buttonNumber == 0, canStillClick {
            setPressed(isInsideView(event))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        setPressed(canStillClick && isInsideView(event))
    }

    override func mouseUp(with event: NSEvent) {
        // Report the end of the press before the click's action runs, since the
        // action may well remove the view.
        setPressed(false)
        super.mouseUp(with: event)
    }

    override func reset() {
        super.reset()
        setPressed(false)
    }
}
