/// The appearance of text fields within a view hierarchy.
///
/// Set with ``View/textFieldStyle(_:)``.
public struct TextFieldStyle: Hashable, Sendable {
    package enum Kind: Hashable, Sendable {
        case automatic
        case plain
    }

    package var kind: Kind

    /// The default text field style of the current backend.
    public static let automatic = Self(kind: .automatic)

    /// A text field style without any decoration.
    ///
    /// Text fields with this style have no border, bezel, background or focus
    /// ring, which is useful when drawing a custom box around a text field.
    /// Backends that don't support this style use the default text field
    /// appearance instead.
    public static let plain = Self(kind: .plain)
}

extension TextFieldStyle: CustomStringConvertible {
    public var description: String {
        "\(kind)"
    }
}
