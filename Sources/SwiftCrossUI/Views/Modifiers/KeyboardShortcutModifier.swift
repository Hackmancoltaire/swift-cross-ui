/// A key combination that activates a menu item.
///
/// A shortcut always includes the platform's primary modifier key: Command on
/// macOS, and Control on Windows and Linux. Shift can optionally be added.
public struct KeyboardShortcut: Hashable, Sendable {
    /// The shortcut's key; either a lowercase ASCII letter or an ASCII digit.
    public let key: Character
    /// Whether the shortcut requires Shift to be held in addition to the
    /// platform's primary modifier key.
    public let shift: Bool

    /// Creates a keyboard shortcut consisting of the platform's primary
    /// modifier key (Command on macOS, Control elsewhere), optionally Shift,
    /// and the given key.
    ///
    /// - Precondition: `key` must be an ASCII letter or digit. Uppercase letters
    ///   are converted to lowercase; use `shift` to require Shift.
    /// - Parameters:
    ///   - key: The shortcut's key.
    ///   - shift: Whether the shortcut requires Shift to be held.
    public init(_ key: Character, shift: Bool = false) {
        precondition(
            key.isASCII && (key.isLetter || key.isNumber),
            "KeyboardShortcut key must be an ASCII letter or digit, got '\(key)'"
        )
        self.key = Character(key.lowercased())
        self.shift = shift
    }
}

struct KeyboardShortcutModifier<Child: View>: View {
    var body: TupleView1<Child>
    var shortcut: KeyboardShortcut

    init(_ child: Child, shortcut: KeyboardShortcut) {
        self.body = TupleView1(child)
        self.shortcut = shortcut
    }

    public var _asMenuItems: [MenuItem] {
        body._asMenuItems.map { .shortcut($0, shortcut) }
    }
}

extension View {
    /// Assigns a keyboard shortcut to a menu item.
    ///
    /// Applies to ``Button``s and ``Toggle``s used as menu items, such as in a
    /// ``CommandMenu``. Shortcuts of an app's ``CommandMenu``s are active
    /// whenever one of the app's windows has focus. Backends that don't support
    /// keyboard shortcuts ignore them. Outside of menus, this modifier has no
    /// effect.
    ///
    /// - Parameter shortcut: The shortcut that activates the menu item.
    public func keyboardShortcut(_ shortcut: KeyboardShortcut) -> some View {
        KeyboardShortcutModifier(self, shortcut: shortcut)
    }
}
