/// A cache of the offsets and types of each view type's observable properties.
///
/// The keys are the `ObjectIdentifier`s of view types that we have already
/// inspected.
@MainActor
private var observablePropertyFieldsCache: [ObjectIdentifier: ObservablePropertyFields] = [:]

/// The locations of a type's observable properties (e.g. `@State` properties).
///
/// The fields are found using reflection the first time a value of a given type
/// is inspected, and cached by type, so that building a view doesn't require
/// reflecting over every field of every view.
struct ObservablePropertyFields {
    /// The offsets and types of each of the type's observable properties.
    private var fields: [(offset: Int, type: any ObservableProperty.Type)] = []

    /// Gets the observable properties of the given value.
    ///
    /// - Parameter value: The value to get the observable properties of.
    /// - Returns: The value's observable properties, in declaration order.
    @MainActor
    static func properties<Base>(of value: Base) -> [any ObservableProperty] {
        let fields: ObservablePropertyFields
        if let cachedFields = observablePropertyFieldsCache[ObjectIdentifier(Base.self)] {
            fields = cachedFields
        } else {
            fields = ObservablePropertyFields(for: value)
            observablePropertyFieldsCache[ObjectIdentifier(Base.self)] = fields
        }
        return fields.properties(of: value)
    }

    /// Finds the observable properties of the given value's type.
    private init<Base>(for value: Base) {
        // Unlikely shortcut, but worthwhile when we can.
        guard MemoryLayout<Base>.size > 0 else { return }

        forEachField(of: value) { name, offset, fieldValue in
            #if DEBUG
                if name == "state", fieldValue is ObservableObject {
                    logger.warning(
                        """
                        the View.state protocol requirement has been removed in favour of \
                        SwiftUI-style @State annotations; decorate \(Base.self).state \
                        with the @State property wrapper to restore previous behaviour
                        """
                    )
                }
            #endif

            if let type = type(of: fieldValue) as? any ObservableProperty.Type {
                fields.append((offset, type))
            }
        }
    }

    /// Reads the observable properties of a value of the type that the fields
    /// were found for.
    private func properties<Base>(of value: Base) -> [any ObservableProperty] {
        fields.map { field in
            func getProperty<Property: ObservableProperty>(
                _: Property.Type
            ) -> any ObservableProperty {
                SwiftCrossUI.getProperty(Property.self, of: value, at: field.offset)
            }
            return getProperty(field.type)
        }
    }
}
