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

/// Makes GtkFixed (SwiftCrossUI's generic container) ignore pointer events that
/// land on its own empty area, so that a container placed over other widgets
/// doesn't swallow clicks meant for them. Children are picked as before, and a
/// GtkFixed that has been marked with `gtk_mark_event_target` (because it has
/// event controllers, e.g. for tap or hover gestures) keeps the default
/// behaviour. Safe to call more than once.
void gtk_fixed_make_pass_through(void);

/// Marks a widget as a pointer event target (it has event controllers), so that
/// it stays pickable after `gtk_fixed_make_pass_through`.
void gtk_mark_event_target(GtkWidget *widget);

#ifdef __cplusplus
}
#endif /* __cplusplus */

#endif /* __GTK_HELPERS_H__ */
