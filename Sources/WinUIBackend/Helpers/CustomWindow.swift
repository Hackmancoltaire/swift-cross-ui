@_spi(Backends) import SwiftCrossUI
import WinUI
import WinAppSDK
import WinSDK

public class CustomWindow: WinUI.Window {
    /// Hardcoded menu bar height from MenuBar_themeresources.xaml in the
    /// microsoft-ui-xaml repository (the MenuBarHeight property)
    private static let menuBarHeight = 40

    var menuBar = WinUI.MenuBar()
    var child: WinUIBackend.Widget?
    var grid: WinUI.Grid
    var cachedAppWindow: WinAppSDK.AppWindow!
    var isActive = false
    var currentAlert: WinUIBackend.Alert?

    private(set) var menuBarIsVisible = false

    /// A keyboard shortcut of an application menu item.
    struct MenuShortcut {
        /// The virtual key code of the shortcut's key.
        var virtualKey: Int32
        /// Whether the shortcut requires Shift (in addition to Control).
        var shift: Bool
        /// The action to perform when the shortcut is pressed.
        var action: @MainActor () -> Void
    }

    /// The keyboard shortcuts of the application menu's items.
    ///
    /// These are matched against key presses anywhere in the window. We don't
    /// use `KeyboardAccelerator`s because a menu flyout item's accelerators only
    /// work once its menu has been opened (the item isn't in the visual tree
    /// before then), and only while focus is within the window's content.
    var menuShortcuts: [MenuShortcut] = []

    /// The virtual key code of the shortcut that was last activated, until the
    /// key gets released. Prevents a held key from repeatedly activating it.
    private var heldShortcutKey: Int32?

    /// The amount of height to subtract off the window height to obtain the
    /// window's available content height.
    var contentHeightAdjustment: Int {
        menuBarIsVisible ? Self.menuBarHeight : 0
    }

    var scaleFactor: Double {
        // I'm leaving this code here for future travellers. Be warned that this always
        // seems to return 100% even if the scale factor is set to 125% in settings.
        // Perhaps it's only the device's built-in default scaling? But that seems pretty
        // useless, and isn't what the docs seem to imply.
        //
        //   var deviceScaleFactor = SCALE_125_PERCENT
        //   _ = GetScaleFactorForMonitor(monitor, &deviceScaleFactor)

        let hwnd = cachedAppWindow.getHWND()!
        let monitor = MonitorFromWindow(hwnd, DWORD(bitPattern: MONITOR_DEFAULTTONEAREST))!

        var x: UINT = 0
        var y: UINT = 0
        let result = GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &x, &y)

        let windowScaleFactor: Double
        if result == S_OK {
            windowScaleFactor = Double(x) / Double(USER_DEFAULT_SCREEN_DPI)
        } else {
            logger.warning("failed to get window scale factor, defaulting to 1.0")
            windowScaleFactor = 1
        }

        return windowScaleFactor
    }

    public override init() {
        grid = WinUI.Grid()

        super.init()

        let menuBarRowDefinition = WinUI.RowDefinition()
        let contentRowDefinition = WinUI.RowDefinition()
        grid.rowDefinitions.append(menuBarRowDefinition)
        grid.rowDefinitions.append(contentRowDefinition)
        grid.children.append(menuBar)
        WinUI.Grid.setRow(menuBar, 0)
        self.content = grid

        grid.previewKeyDown.addHandler { [weak self] _, args in
            guard let self, let args else { return }
            self.handleMenuShortcutKeyDown(args)
        }
        grid.previewKeyUp.addHandler { [weak self] _, args in
            guard let self, let args else { return }
            if Int32(args.key.rawValue) == self.heldShortcutKey {
                self.heldShortcutKey = nil
            }
        }

        // NB: This event fires when the window is activated _or_ deactivated.
        self.activated.addHandler { [weak self] _, args in
            switch args?.windowActivationState {
                case .codeActivated, .pointerActivated: self?.isActive = true

                case .deactivated: self?.isActive = false

                // NB: The compiler apparently thinks we didn't exhaustively switch
                // over this enum without this `default` (even after adding a `case nil`).
                // Might be because it doesn't treat the underlying C enum as a Swift enum?
                default: break
            }
        }

        // Caching appWindow is apparently a good idea in terms of performance:
        // https://github.com/thebrowsercompany/swift-winrt/issues/199#issuecomment-2611006020
        cachedAppWindow = appWindow

        // Default to not showing the menu bar; we only want to show it when it's non-empty
        setMenuBarVisible(menuBarIsVisible)
    }

    /// Sets whether the menu bar of the current window is visible. The menu bar
    /// is what holds the in-window app menu, it's not the title bar (the one with
    /// the window controls).
    public func setMenuBarVisible(_ visible: Bool) {
        grid.rowDefinitions[0]!.height = WinUI.GridLength(
            value: visible ? Double(Self.menuBarHeight) : 0,
            gridUnitType: .pixel
        )
        menuBarIsVisible = visible
    }

    /// Activates the application menu shortcut matching a key press, if any.
    private func handleMenuShortcutKeyDown(_ args: KeyRoutedEventArgs) {
        // Shortcuts are Control (+ Shift) + key; ignore presses involving Alt.
        guard GetKeyState(VK_CONTROL) < 0, GetKeyState(VK_MENU) >= 0 else {
            return
        }

        let key = Int32(args.key.rawValue)
        let isShiftPressed = GetKeyState(VK_SHIFT) < 0
        guard
            let shortcut = menuShortcuts.first(where: {
                $0.virtualKey == key && $0.shift == isShiftPressed
            })
        else {
            return
        }

        args.handled = true
        // Ignore auto-repeated key presses.
        guard heldShortcutKey != key else {
            return
        }
        heldShortcutKey = key

        // XAML events are delivered on the UI thread.
        MainActor.assumeIsolated {
            shortcut.action()
        }
    }

    public func setChild(_ child: WinUIBackend.Widget) {
        self.child = child
        grid.children.append(child)
        WinUI.Grid.setRow(child, 1)
    }
}
