extension View {
    /// A view modifier that runs an action whenever a piece of state changes.
    ///
    /// - Parameters:
    ///   - value: The value to observe for changes. Must be `Equatable`.
    ///   - initial: Whether to call `action` when the view first appears.
    ///   - action: The action to perform.
    public func onChange<Value: Equatable>(
        of value: Value,
        initial: Bool = false,
        perform action: @escaping () -> Void
    ) -> some View {
        OnChangeModifier(
            body: TupleView1(self),
            value: value,
            action: action,
            initial: initial
        )
    }
}

struct OnChangeModifier<Value: Equatable, Content: View>: View {
    /// Storage for the most recently observed value.
    ///
    /// The previous value only needs to be persisted, not observed, so it's
    /// kept in a reference type that ``State`` persists but never publishes
    /// changes for. Storing it directly in `@State` caused every change of
    /// the observed value to lay out the modifier's entire subtree a second
    /// time.
    final class Storage {
        var previousValue: Value?
    }

    /// Wraps ``Storage`` so that ``State`` treats it as a plain value. The
    /// wrapper itself is never reassigned.
    struct StorageBox {
        let storage = Storage()
    }

    @State var storageBox = StorageBox()

    var body: TupleView1<Content>

    var value: Value
    var action: () -> Void
    var initial: Bool

    // TODO: Should this go in computeLayout or commit?
    func computeLayout<Backend: BaseAppBackend>(
        _ widget: Backend.Widget,
        children: any ViewGraphNodeChildren,
        proposedSize: ProposedViewSize,
        environment: EnvironmentValues,
        backend: Backend
    ) -> ViewLayoutResult {
        let storage = storageBox.storage
        if let previousValue = storage.previousValue, value != previousValue {
            action()
        } else if initial, storage.previousValue == nil {
            action()
        }

        storage.previousValue = value

        return defaultComputeLayout(
            widget,
            children: children,
            proposedSize: proposedSize,
            environment: environment,
            backend: backend
        )
    }
}
