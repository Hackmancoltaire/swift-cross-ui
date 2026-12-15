import CGtk
import Gtk
@_spi(Backends) import SwiftCrossUI

extension GtkBackend: BackendFeatures.ScrollIntoView {
    public func scrollIntoView(_ widget: Widget) {
        // Wait until the widget has been positioned by the current update.
        runInMainThread { [weak widget] in
            guard
                let widget,
                let scrolledWindow = gtk_widget_get_ancestor(
                    widget.widgetPointer,
                    gtk_scrolled_window_get_type()
                )
            else {
                return
            }

            // Find the widget's top edge in the scrolled window's coordinates.
            var x = 0.0
            var y = 0.0
            guard
                gtk_widget_translate_coordinates(
                    widget.widgetPointer,
                    scrolledWindow,
                    0,
                    0,
                    &x,
                    &y
                ) != 0
            else {
                return
            }

            // GtkScrolledWindow is an opaque type, so it's imported as an
            // OpaquePointer.
            guard
                let adjustment = gtk_scrolled_window_get_vadjustment(
                    OpaquePointer(scrolledWindow)
                )
            else {
                return
            }

            // Leave the widget's top edge a small margin below the top of the
            // visible area.
            let margin = 12.0
            gtk_adjustment_set_value(
                adjustment,
                gtk_adjustment_get_value(adjustment) + y - margin
            )
        }
    }
}
