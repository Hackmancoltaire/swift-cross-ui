import CGtk
import Gtk

/// A click gesture that keeps track of whether its widget is being pressed,
/// and reports changes to ``pressHandler``.
///
/// The press begins on the gesture's `pressed` signal. It ends on `released`,
/// `stopped` (e.g. the pointer moved too far), `cancel`, and when the widget
/// gets unmapped (a click handler may remove the widget before the release
/// reaches it).
final class PressReportingGestureClick: GestureClick {
    /// Called when the pressed state changes.
    var pressHandler: ((Bool) -> Void)?
    /// Whether the widget is currently being pressed.
    private(set) var isPressed = false

    /// Updates the pressed state, notifying ``pressHandler`` if it changed.
    func setPressed(_ isPressed: Bool) {
        guard isPressed != self.isPressed else {
            return
        }
        self.isPressed = isPressed
        pressHandler?(isPressed)
    }

    /// Starts ending presses on release, cancellation, and when the given
    /// widget (the widget that the gesture gets added to) gets unmapped. Must
    /// only be called once.
    ///
    /// The `pressed` signal is left for the caller to handle, so that it can
    /// call ``setPressed(_:)`` before running its own action.
    func observePressEnd(of widget: Widget) {
        released = { gesture, _, _, _ in
            (gesture as? PressReportingGestureClick)?.setPressed(false)
        }
        stopped = { gesture in
            (gesture as? PressReportingGestureClick)?.setPressed(false)
        }
        cancel = { gesture, _ in
            (gesture as? PressReportingGestureClick)?.setPressed(false)
        }

        // The signal handler holds a strong reference to the gesture, which
        // gets released when the handler is disconnected (at the latest when
        // the widget is finalized).
        let unmapHandler: @convention(c) (
            UnsafeMutableRawPointer?,
            UnsafeMutableRawPointer?
        ) -> Void = { _, data in
            guard let data else { return }
            Unmanaged<PressReportingGestureClick>.fromOpaque(data)
                .takeUnretainedValue()
                .setPressed(false)
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(widget.widgetPointer),
            "unmap",
            unsafeBitCast(unmapHandler, to: GCallback.self),
            Unmanaged.passRetained(self).toOpaque(),
            { data, _ in
                guard let data else { return }
                Unmanaged<PressReportingGestureClick>.fromOpaque(data).release()
            },
            GConnectFlags(rawValue: 0)
        )
    }
}
