#ifndef __GTK_HELPERS_H__
#define __GTK_HELPERS_H__

#include <gtk/gtk.h>

#ifdef __cplusplus
extern "C" {
#endif /* __cplusplus */

GtkWidget *wrapped_gtk_message_dialog_new(void);

// Swift suddenly stopped finding these corresponding `G_*` enum members on its
// own on macOS. Weirdly everything worked in one command run, and then it started
// failing in the next (with identical code). Then when I tried recreating the
// issue on my Mac I could, even though I successfully built Gtk/Gtk3 a few days
// earlier... I'm perplexed, but this does at least solve the issue
extern const GConnectFlags SHIM_G_CONNECT_AFTER;
extern const GConnectFlags SHIM_G_CONNECT_SWAPPED;
extern const GApplicationFlags SHIM_G_APPLICATION_HANDLES_OPEN;

/// Gets the size (in logical pixels) of the usable area of the default display's
/// first monitor. On X11 this is the monitor's work area (which excludes panels
/// and docks), and elsewhere it's the monitor's full geometry. Returns FALSE if
/// the size can't be determined.
gboolean gtk_default_work_area(int *width, int *height);

/// Like `gtk_default_work_area`, but for the monitor that `window` is on. Uses the
/// default display's first monitor if the window hasn't been shown yet.
gboolean gtk_window_work_area(GtkWindow *window, int *width, int *height);

/// Gets whether `window` (excluding its client-side shadow) extends beyond its
/// monitor's work area. On X11 the window's position is taken into account. On
/// other platforms only the window's size can be compared, because the window's
/// position isn't available.
gboolean gtk_window_outside_work_area(GtkWindow *window);

#ifdef __cplusplus
}
#endif /* __cplusplus */

#endif /* __GTK_HELPERS_H__ */
