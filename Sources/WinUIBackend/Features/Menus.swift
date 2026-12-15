@_spi(Backends) import SwiftCrossUI
import WinUI

extension WinUIBackend: BackendFeatures.AttachedMenus {
    public typealias Menu = WinUI.MenuFlyout

    public func createPopoverMenu() -> Menu {
        let flyout = MenuFlyout()
        flyout.placement = .bottomEdgeAlignedLeft
        return flyout
    }

    public func updatePopoverMenu(
        _ menu: Menu,
        content: ResolvedMenu,
        environment: EnvironmentValues
    ) {
        menu.items.clear()
        for item in content.items {
            menu.items.append(renderMenuItem(item, environment: environment))
        }
    }

    public func updateButton(
        _ button: Widget,
        label: String,
        menu: Menu,
        environment: EnvironmentValues
    ) {
        let button = button as! WinUI.Button

        let block = createTextView() as! WinUI.TextBlock
        block.text = label
        button.content = block
        environment.apply(to: block)

        environment.apply(to: button)
        button.flyout = menu
    }

    /// Renders a menu item, ignoring keyboard shortcuts.
    func renderMenuItem(
        _ item: ResolvedMenu.Item,
        environment: EnvironmentValues
    ) -> MenuFlyoutItemBase {
        var shortcuts: [CustomWindow.MenuShortcut]? = nil
        return renderMenuItem(item, environment: environment, shortcuts: &shortcuts)
    }

    /// Renders a menu item.
    ///
    /// - Parameter shortcuts: If non-`nil`, the keyboard shortcuts of the item
    ///   and its subitems get appended to this array (and are shown beside the
    ///   items). If `nil`, keyboard shortcuts are ignored.
    func renderMenuItem(
        _ item: ResolvedMenu.Item,
        environment: EnvironmentValues,
        shortcuts: inout [CustomWindow.MenuShortcut]?
    ) -> MenuFlyoutItemBase {
        switch item {
            case .button(let label, let action):
                let widget = MenuFlyoutItem()
                widget.text = label
                widget.click.addHandler { _, _ in
                    action?()
                }
                widget.isEnabled = environment.isEnabled
                return widget
            case .toggle(let label, let value, let onChange):
                let widget = ToggleMenuFlyoutItem()
                widget.text = label
                widget.isChecked = value
                widget.click.addHandler { [weak widget] _, _ in
                    guard let widget else { return }
                    onChange(widget.isChecked)
                }
                widget.isEnabled = environment.isEnabled
                return widget
            case .separator:
                return MenuFlyoutSeparator()
            case .submenu(let submenu):
                let widget = MenuFlyoutSubItem()
                widget.text = submenu.label
                for subitem in submenu.content.items {
                    widget.items.append(
                        renderMenuItem(subitem, environment: environment, shortcuts: &shortcuts)
                    )
                }
                return widget
            case .modifiedEnvironment(let item, let modification):
                return renderMenuItem(
                    item,
                    environment: modification(environment),
                    shortcuts: &shortcuts
                )
            case .shortcut(let item, let shortcut):
                let widget = renderMenuItem(item, environment: environment, shortcuts: &shortcuts)
                guard
                    shortcuts != nil,
                    let flyoutItem = widget as? MenuFlyoutItem,
                    let activate = Self.shortcutActivation(of: item),
                    let keyCode = shortcut.key.uppercased().unicodeScalars.first?.value
                else {
                    return widget
                }

                flyoutItem.keyboardAcceleratorTextOverride =
                    (shortcut.shift ? "Ctrl+Shift+" : "Ctrl+") + shortcut.key.uppercased()
                shortcuts?.append(
                    CustomWindow.MenuShortcut(
                        // The virtual key codes of A-Z and 0-9 are their ASCII codes.
                        virtualKey: Int32(keyCode),
                        shift: shortcut.shift,
                        // NB: This captures the item strongly, because the Swift wrapper
                        // of a XAML object isn't kept alive by the native menu holding the
                        // object, so a weak reference would always be nil. The closure gets
                        // replaced on the next application menu update.
                        action: {
                            guard flyoutItem.isEnabled else { return }
                            activate(flyoutItem)
                        }
                    )
                )
                return flyoutItem
        }
    }

    /// Returns the action that a keyboard shortcut for the given menu item should
    /// perform: a button's action, or flipping a toggle's state. Returns `nil`
    /// for items that can't be activated.
    private static func shortcutActivation(
        of item: ResolvedMenu.Item
    ) -> (@MainActor (MenuFlyoutItem) -> Void)? {
        switch item {
            case .button(_, let action):
                guard let action else { return nil }
                return { _ in action() }
            case .toggle(_, _, let onChange):
                return { widget in
                    guard let toggle = widget as? ToggleMenuFlyoutItem else { return }
                    toggle.isChecked.toggle()
                    onChange(toggle.isChecked)
                }
            case .modifiedEnvironment(let item, _), .shortcut(let item, _):
                return shortcutActivation(of: item)
            case .separator, .submenu:
                return nil
        }
    }
}
