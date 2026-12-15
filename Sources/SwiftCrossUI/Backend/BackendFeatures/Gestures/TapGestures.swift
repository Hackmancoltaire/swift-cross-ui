extension BackendFeatures {
    /// Backend methods for tap gesture handling.
    ///
    /// These are used by ``View/onTapGesture(gesture:perform:)`` and
    /// ``View/onTapGesture(gesture:onPressChange:perform:)``.
    @MainActor
    public protocol TapGestures: Core {
        /// Wraps a view in a container that can receive tap gesture events.
        ///
        /// Some backends may not have to wrap the child, in which case they may
        /// just return the child as is.
        ///
        /// - Parameters:
        ///   - child: The child to wrap.
        ///   - gesture: The gesture to listen for.
        /// - Returns: A widget that can receive tap gesture events.
        func createTapGestureTarget(
            wrapping child: Widget,
            gesture: TapGesture
        ) -> Widget

        /// Update the tap gesture target with a new action.
        ///
        /// The new action replaces the old action.
        ///
        /// - Parameters:
        ///   - tapGestureTarget: The tap gesture target to update.
        ///   - gesture: The gesture to listen for.
        ///   - environment: The current environment.
        ///   - action: The action to perform when a tap gesture occurs.
        func updateTapGestureTarget(
            _ tapGestureTarget: Widget,
            gesture: TapGesture,
            environment: EnvironmentValues,
            action: @escaping () -> Void
        )

        /// Sets the handler that a tap gesture target should notify when its
        /// pressed state changes.
        ///
        /// Only applies to ``TapGesture/primary`` gestures. The target should
        /// call `handler` with `true` when a press begins on it (e.g. the mouse
        /// button goes down over it), and with `false` when the press is
        /// released, moves off the target, or gets cancelled. Reporting presses
        /// mustn't change when the target's action gets performed.
        ///
        /// If presses stop being reported during a press (the handler gets set
        /// to `nil`, or the target stops handling primary taps), the target
        /// should report the end of the press to the previous handler.
        ///
        /// A default implementation that never reports presses is provided for
        /// backends that can't support it.
        ///
        /// - Parameters:
        ///   - tapGestureTarget: The tap gesture target to update.
        ///   - handler: The handler to call with the target's new pressed state,
        ///     or `nil` to stop reporting presses.
        func updateTapGesturePressHandler(
            _ tapGestureTarget: Widget,
            handler: ((Bool) -> Void)?
        )
    }
}

// MARK: Default Implementations

extension BackendFeatures.TapGestures {
    public func updateTapGesturePressHandler(
        _ tapGestureTarget: Widget,
        handler: ((Bool) -> Void)?
    ) {
        // Backends that can't report presses simply never call the handler.
    }
}
