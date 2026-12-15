@_spi(Backends) import SwiftCrossUI
import WinUI
import UWP

extension WinUIBackend: BackendFeatures.TapGestures {
    public func createTapGestureTarget(wrapping child: Widget, gesture: TapGesture) -> Widget {
        if gesture != .primary {
            fatalError("Unsupported gesture type \(gesture)")
        }
        let tapGestureTarget = TapGestureTarget()
        insert(child, into: tapGestureTarget, at: 0)
        tapGestureTarget.child = child

        // Set a background so that the click target's entire area gets hit
        // tested. The background we set is transparent so that it doesn't
        // change the visual appearance of the view.
        let brush = SolidColorBrush()
        brush.color = UWP.Color(a: 0, r: 0, g: 0, b: 0)
        tapGestureTarget.background = brush

        tapGestureTarget.pointerPressed.addHandler { [weak tapGestureTarget] _, _ in
            guard let tapGestureTarget else { return }
            // Report the press before running the click handler, since the
            // click handler may remove the target.
            tapGestureTarget.setPressed(true)
            tapGestureTarget.clickHandler?()
        }

        // The press ends when the pointer is released, leaves the target, or
        // the press gets cancelled or loses capture.
        tapGestureTarget.pointerReleased.addHandler { [weak tapGestureTarget] _, _ in
            tapGestureTarget?.setPressed(false)
        }
        tapGestureTarget.pointerExited.addHandler { [weak tapGestureTarget] _, _ in
            tapGestureTarget?.setPressed(false)
        }
        tapGestureTarget.pointerCanceled.addHandler { [weak tapGestureTarget] _, _ in
            tapGestureTarget?.setPressed(false)
        }
        tapGestureTarget.pointerCaptureLost.addHandler { [weak tapGestureTarget] _, _ in
            tapGestureTarget?.setPressed(false)
        }
        // The click handler runs on press, so a click that changes the view
        // hierarchy can unload the target before the release reaches it.
        tapGestureTarget.unloaded.addHandler { [weak tapGestureTarget] _, _ in
            tapGestureTarget?.setPressed(false)
        }
        return tapGestureTarget
    }

    public func updateTapGestureTarget(
        _ tapGestureTarget: Widget,
        gesture: TapGesture,
        environment: EnvironmentValues,
        action: @escaping () -> Void
    ) {
        if gesture != .primary {
            fatalError("Unsupported gesture type \(gesture)")
        }
        let tapGestureTarget = tapGestureTarget as! TapGestureTarget
        tapGestureTarget.clickHandler = environment.isEnabled ? action : {}
    }

    public func updateTapGesturePressHandler(
        _ tapGestureTarget: Widget,
        handler: ((Bool) -> Void)?
    ) {
        let tapGestureTarget = tapGestureTarget as! TapGestureTarget
        if handler == nil {
            // End any press in progress, reporting it to the previous handler.
            tapGestureTarget.setPressed(false)
        }
        tapGestureTarget.pressHandler = handler
    }
}
