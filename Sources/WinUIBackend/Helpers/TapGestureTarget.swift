import WinUI

final class TapGestureTarget: WinUI.Canvas {
    var clickHandler: (() -> Void)?
    var child: WinUI.FrameworkElement?
    /// Called when the target's pressed state changes.
    var pressHandler: ((Bool) -> Void)?
    /// Whether the target is currently being pressed.
    private(set) var isPressed = false

    /// Updates the target's pressed state, notifying ``pressHandler`` if it
    /// changed.
    func setPressed(_ isPressed: Bool) {
        guard isPressed != self.isPressed else {
            return
        }
        self.isPressed = isPressed
        pressHandler?(isPressed)
    }
}
