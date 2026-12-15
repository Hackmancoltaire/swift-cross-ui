@_spi(Backends) import SwiftCrossUI
import WinUI

extension WinUIBackend: BackendFeatures.ApplicationMenus {
    public func setApplicationMenu(
        _ submenus: [ResolvedMenu.Submenu],
        environment: EnvironmentValues
    ) {
        applicationMenu = (submenus, environment)

        let items = submenus.map { submenu in
            let item = MenuBarItem()
            item.title = submenu.label
            for subitem in submenu.content.items {
                item.items.append(
                    renderMenuItem(subitem, environment: environment)
                )
            }
            return item
        }

        for window in windows {
            window.menuBar.items.clear()
            for item in items {
                window.menuBar.items.append(item)
            }
            let menuBarWasVisible = window.menuBarIsVisible
            window.setMenuBarVisible(!items.isEmpty)
            window.menuBar.requestedTheme = .dark

            // Showing or hiding the menu bar changes the content's available
            // height without resizing the window, so no resize event gets
            // triggered. Notify the resize handler so that the content gets
            // laid out at its new size.
            if window.menuBarIsVisible != menuBarWasVisible {
                window.resizeHandler?(size(ofWindow: window))
            }
        }
    }
}
