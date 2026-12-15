import CGtk
import Gtk
import GtkCHelpers
@_spi(Backends) import SwiftCrossUI

extension GtkBackend: BackendFeatures.CoreWindowing {
    public typealias Window = Gtk.ApplicationWindow

    public var supportsMultipleWindows: Bool { true }
    public var canOverrideWindowColorScheme: Bool { false }
    public var restoresWindowFrames: Bool { false }

    public func createWindow(withDefaultSize defaultSize: SIMD2<Int>?, id: String) -> Window {
        let window: Gtk.ApplicationWindow
        if let precreatedWindow {
            self.precreatedWindow = nil
            window = precreatedWindow
        } else {
            window = Gtk.ApplicationWindow(application: gtkApp)
        }

        windows.append(window)
        watchMonitors()

        if var defaultSize {
            // Shrink default sizes that wouldn't fit on the screen. The window
            // hasn't been shown yet, so use the first monitor's work area, and
            // leave room for a title bar (which can't be measured yet).
            var workAreaWidth: Int32 = 0
            var workAreaHeight: Int32 = 0
            if gtk_default_work_area(&workAreaWidth, &workAreaHeight) != 0 {
                let titlebarAllowance = 48
                defaultSize.x = min(defaultSize.x, Int(workAreaWidth))
                defaultSize.y = min(defaultSize.y, Int(workAreaHeight) - titlebarAllowance)
            }

            window.defaultSize = Size(
                width: defaultSize.x,
                height: defaultSize.y
            )
        }

        window.setChild(Gtk.Box())

        window.notifyIsActive = { _ in
            self.rootEnvironmentChangeHandler?()
        }

        return window
    }

    public func updateWindow(_ window: Window, environment: EnvironmentValues) {
        // TODO(stackotter): Support preferredColorScheme
    }

    public func setTitle(ofWindow window: Window, to title: String) {
        window.title = title
    }

    public func setChild(ofWindow window: Window, to child: Widget) {
        let container = wrapInCustomRootContainer(child)
        window.setChild(container)
    }

    public func size(ofWindow window: Window) -> SIMD2<Int> {
        let child = window.getChild() as! CustomRootWidget
        let size = child.getSize()
        return SIMD2(size.width, size.height)
    }

    public func isWindowProgrammaticallyResizable(_ window: Window) -> Bool {
        // TODO: Detect whether window is fullscreen
        return true
    }

    public func setSize(ofWindow window: Window, to requestedSize: SIMD2<Int>) {
        let child = window.getChild() as! CustomRootWidget
        let newSize = committedSize(ofWindow: window, for: requestedSize)
        window.size = Size(
            width: newSize.x,
            height: newSize.y + menubarHeight(ofWindow: window) + titlebarHeight(ofWindow: window)
        )
        child.preemptAllocatedSize(allocatedWidth: newSize.x, allocatedHeight: newSize.y)
    }

    /// Limits window sizes to the work area of the window's monitor.
    ///
    /// SwiftCrossUI grows windows to fit their content's minimum size. Without
    /// this limit, content with a minimum size larger than the screen would make
    /// the window larger than the screen (with some of the window's controls
    /// off-screen), and the window would stay that large even after that content
    /// went away.
    public func committedSize(
        ofWindow window: Window,
        for requestedSize: SIMD2<Int>
    ) -> SIMD2<Int> {
        let maximumSize = maximumContentSize(ofWindow: window)
        return SIMD2(
            min(requestedSize.x, maximumSize.x),
            min(requestedSize.y, maximumSize.y)
        )
    }

    /// Gets the largest content size that fits within the work area of the
    /// window's monitor, after accounting for the window's title bar and menu bar.
    func maximumContentSize(ofWindow window: Window) -> SIMD2<Int> {
        var width: Int32 = 0
        var height: Int32 = 0
        guard gtk_window_work_area(window.widgetPointer.cast(), &width, &height) != 0 else {
            return SIMD2(Int.max, Int.max)
        }
        let barsHeight = menubarHeight(ofWindow: window) + titlebarHeight(ofWindow: window)
        return SIMD2(max(1, Int(width)), max(1, Int(height) - barsHeight))
    }

    /// Fits windows to the work area again after the screen has changed (e.g.
    /// the resolution changed or a monitor was disconnected).
    ///
    /// Minimum sizes get limited to the new work area, because GTK won't shrink a
    /// window below its minimum size. Windows that no longer lie within the work
    /// area get maximized, because GTK can't move windows, and window managers
    /// generally leave such windows partially off-screen. The window manager then
    /// resizes the window, and SwiftCrossUI lays it out again via its resize handler.
    func refitWindows() {
        for window in windows {
            let maximumSize = maximumContentSize(ofWindow: window)
            if let minimumSize = requestedMinimumWindowSizes[ObjectIdentifier(window)] {
                window.setMinimumSize(
                    to: Size(
                        width: min(minimumSize.x, maximumSize.x),
                        height: min(minimumSize.y, maximumSize.y)
                    )
                )
            }

            let gtkWindow: UnsafeMutablePointer<GtkWindow> = window.widgetPointer.cast()
            guard
                gtk_window_is_maximized(gtkWindow) == 0,
                gtk_window_is_fullscreen(gtkWindow) == 0
            else {
                continue
            }

            if gtk_window_outside_work_area(gtkWindow) != 0 {
                gtk_window_maximize(gtkWindow)
            }
        }
    }

    /// Calls ``refitWindows()`` whenever the default display's monitors change,
    /// or any monitor's geometry changes.
    func watchMonitors() {
        guard
            !isWatchingMonitors,
            let display = gdk_display_get_default(),
            let monitors = gdk_display_get_monitors(display)
        else {
            return
        }
        isWatchingMonitors = true

        let itemsChanged: @convention(c) (
            gpointer?,
            guint,
            guint,
            guint,
            gpointer?
        ) -> Void = { monitors, _, _, _, backend in
            guard let monitors, let backend else { return }
            let backendInstance = Unmanaged<GtkBackend>.fromOpaque(backend)
                .takeUnretainedValue()
            MainActor.assumeIsolated {
                backendInstance.watchGeometry(ofMonitors: OpaquePointer(monitors))
                backendInstance.screenDidChange()
            }
        }

        // NB: The backend lives for the lifetime of the app, so it doesn't
        // have to be retained by the signal handler.
        g_signal_connect_data(
            UnsafeMutableRawPointer(monitors),
            "items-changed",
            unsafeBitCast(itemsChanged, to: GCallback.self),
            Unmanaged.passUnretained(self).toOpaque(),
            nil,
            GConnectFlags(rawValue: 0)
        )
        watchGeometry(ofMonitors: monitors)
    }

    /// Watches the geometry of each of the given monitors that isn't already
    /// being watched.
    func watchGeometry(ofMonitors monitors: OpaquePointer) {
        let geometryChanged: @convention(c) (gpointer?, gpointer?, gpointer?) -> Void = {
            _, _, backend in
            guard let backend else { return }
            let backendInstance = Unmanaged<GtkBackend>.fromOpaque(backend)
                .takeUnretainedValue()
            MainActor.assumeIsolated {
                backendInstance.screenDidChange()
            }
        }

        for i in 0..<g_list_model_get_n_items(monitors) {
            guard let monitor = g_list_model_get_item(monitors, i) else {
                continue
            }

            // Keep the reference returned by g_list_model_get_item for monitors
            // that we're watching, so that their pointers stay unique.
            guard watchedMonitors.insert(monitor).inserted else {
                g_object_unref(monitor)
                continue
            }

            g_signal_connect_data(
                monitor,
                "notify::geometry",
                unsafeBitCast(geometryChanged, to: GCallback.self),
                Unmanaged.passUnretained(self).toOpaque(),
                nil,
                GConnectFlags(rawValue: 0)
            )
        }
    }

    /// Refits windows to the work area after a screen change.
    func screenDidChange() {
        // Refit windows once the change has been fully processed, then again
        // shortly after, because X11 window managers publish the new work area
        // a moment after the monitor's geometry changes.
        runInMainThread { [weak self] in
            self?.refitWindows()
        }
        GtkBackend.runInMainThread(afterMilliseconds: 500) { [weak self] in
            self?.refitWindows()
        }
    }

    public func setSizeLimits(
        ofWindow window: Window,
        minimum minimumSize: SIMD2<Int>,
        maximum maximumSize: SIMD2<Int>?
    ) {
        // Limit the minimum size to the work area, because GTK grows windows to
        // their minimum size even if that makes them larger than the screen.
        requestedMinimumWindowSizes[ObjectIdentifier(window)] = minimumSize
        let maximumSize = maximumContentSize(ofWindow: window)
        window.setMinimumSize(
            to: Size(
                width: min(minimumSize.x, maximumSize.x),
                height: min(minimumSize.y, maximumSize.y)
            )
        )

        // NB: GTK does not support setting maximum sizes for widgets. It just doesn't.
        // https://discourse.gnome.org/t/how-to-build-fixed-size-windows-in-gtk-4/22807/10
        if maximumSize != nil {
            debugLogOnce("GTK does not support setting maximum window sizes")
        }
    }

    public func setResizeHandler(
        ofWindow window: Window,
        to action: @escaping (_ newSize: SIMD2<Int>) -> Void
    ) {
        let child = window.getChild() as! CustomRootWidget
        child.setResizeHandler { size in
            self.runInMainThread {
                action(SIMD2(size.width, size.height))
            }
        }
    }

    public func show(window: Window) {
        window.show()
    }

    public func activate(window: Window) {
        window.present()
    }

    public func computeWindowEnvironment(
        window: Window,
        rootEnvironment: EnvironmentValues
    ) -> EnvironmentValues {
        // TODO: Record window scale factor in here
        rootEnvironment
            .with(\.scenePhase, window.isActive ? .active : .inactive)
    }

    public func setWindowEnvironmentChangeHandler(
        of window: Window,
        to action: @escaping @Sendable @MainActor () -> Void
    ) {
        // TODO: Notify when window scale factor changes
    }

    func wrapInCustomRootContainer(_ widget: Widget) -> Widget {
        let container = CustomRootWidget()
        container.setChild(to: widget)
        return container
    }

    /// Returns the height of the window's client-side title bar, or 0 if it
    /// doesn't have one. The window's size includes its client-side title bar.
    func titlebarHeight(ofWindow window: Window) -> Int {
        guard let titlebar = gtk_window_get_titlebar(window.widgetPointer.cast()) else {
            return 0
        }
        var minimum: gint = 0
        var natural: gint = 0
        gtk_widget_measure(titlebar, GTK_ORIENTATION_VERTICAL, -1, &minimum, &natural, nil, nil)
        return Int(natural)
    }

    func menubarHeight(ofWindow window: Window) -> Int {
        #if os(macOS)
            return 0
        #else
            if window.showMenuBar {
                // TODO: Don't hardcode this (if possible), because some Gtk
                //   themes may affect the height of the menu bar.
                25
            } else {
                0
            }
        #endif
    }
}
