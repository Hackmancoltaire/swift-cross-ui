#include "gtk_helpers.h"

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

static gboolean (*fixed_contains)(GtkWidget *, double, double) = NULL;

static gboolean pass_through_contains(GtkWidget *widget, double x, double y) {
    if (!g_object_get_data(G_OBJECT(widget), "scui-event-target")) {
        return FALSE;
    }
    return fixed_contains(widget, x, y);
}

void gtk_fixed_make_pass_through(void) {
    if (fixed_contains) {
        return;
    }
    GtkWidgetClass *klass = GTK_WIDGET_CLASS(g_type_class_ref(GTK_TYPE_FIXED));
    fixed_contains = klass->contains;
    klass->contains = pass_through_contains;
}

void gtk_mark_event_target(GtkWidget *widget) {
    g_object_set_data(G_OBJECT(widget), "scui-event-target", GINT_TO_POINTER(1));
}
