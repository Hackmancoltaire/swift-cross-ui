#include "gtk_helpers.h"
#ifdef GDK_WINDOWING_X11
#include <gdk/x11/gdkx.h>
#endif

GtkWidget *wrapped_gtk_message_dialog_new() {
    #pragma clang diagnostic push
    #pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return gtk_message_dialog_new(
        NULL,
        GTK_DIALOG_MODAL | GTK_DIALOG_DESTROY_WITH_PARENT,
        GTK_MESSAGE_INFO,
        GTK_BUTTONS_NONE,
        ""
    );
    #pragma clang diagnostic pop
}

const GConnectFlags SHIM_G_CONNECT_AFTER = G_CONNECT_AFTER;
const GConnectFlags SHIM_G_CONNECT_SWAPPED = G_CONNECT_AFTER;
const GApplicationFlags SHIM_G_APPLICATION_HANDLES_OPEN = G_APPLICATION_HANDLES_OPEN;

// Gets the usable area of the given monitor; see `gtk_default_work_area`.
static GdkRectangle monitor_work_area(GdkDisplay *display, GdkMonitor *monitor) {
    GdkRectangle area;
    gdk_monitor_get_geometry(monitor, &area);
#ifdef GDK_WINDOWING_X11
    if (GDK_IS_X11_DISPLAY(display)) {
        gdk_x11_monitor_get_workarea(monitor, &area);
    }
#endif
    return area;
}

gboolean gtk_default_work_area(int *width, int *height) {
    GdkDisplay *display = gdk_display_get_default();
    if (!display) {
        return FALSE;
    }

    GListModel *monitors = gdk_display_get_monitors(display);
    if (!monitors || g_list_model_get_n_items(monitors) == 0) {
        return FALSE;
    }

    GdkMonitor *monitor = g_list_model_get_item(monitors, 0);
    GdkRectangle area = monitor_work_area(display, monitor);
    g_object_unref(monitor);

    *width = area.width;
    *height = area.height;
    return area.width > 0 && area.height > 0;
}

gboolean gtk_window_work_area(GtkWindow *window, int *width, int *height) {
    GdkDisplay *display = gdk_display_get_default();
    GdkSurface *surface = window ? gtk_native_get_surface(GTK_NATIVE(window)) : NULL;
    GdkMonitor *monitor =
        display && surface ? gdk_display_get_monitor_at_surface(display, surface) : NULL;
    if (!monitor) {
        return gtk_default_work_area(width, height);
    }

    GdkRectangle area = monitor_work_area(display, monitor);
    *width = area.width;
    *height = area.height;
    return area.width > 0 && area.height > 0;
}

gboolean gtk_window_outside_work_area(GtkWindow *window) {
    GdkSurface *surface = gtk_native_get_surface(GTK_NATIVE(window));
    GdkDisplay *display = gdk_display_get_default();
    if (!surface || !display) {
        return FALSE;
    }

    GdkMonitor *monitor = gdk_display_get_monitor_at_surface(display, surface);
    if (!monitor) {
        return FALSE;
    }

    GdkRectangle area = monitor_work_area(display, monitor);
    int width = gtk_widget_get_width(GTK_WIDGET(window));
    int height = gtk_widget_get_height(GTK_WIDGET(window));
    // Tolerate small rounding differences.
    const int slack = 2;

#ifdef GDK_WINDOWING_X11
    if (GDK_IS_X11_DISPLAY(display)) {
        // The window's frame starts inside of its surface, after the client-side shadow.
        double shadowX = 0, shadowY = 0;
        gtk_native_get_surface_transform(GTK_NATIVE(window), &shadowX, &shadowY);

        Display *xdisplay = GDK_DISPLAY_XDISPLAY(display);
        Window xwindow = gdk_x11_surface_get_xid(surface);
        Window child;
        int x = 0, y = 0;
        XTranslateCoordinates(
            xdisplay, xwindow, DefaultRootWindow(xdisplay),
            (int)shadowX, (int)shadowY, &x, &y, &child
        );
        return x < area.x - slack || y < area.y - slack
            || x + width > area.x + area.width + slack
            || y + height > area.y + area.height + slack;
    }
#endif

    return width > area.width + slack || height > area.height + slack;
}
