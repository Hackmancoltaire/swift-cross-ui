import CGtk

/// Application-wide GTK settings (`GtkSettings`).
public class Settings: GObject {
    /// The settings of the default display, or `nil` if there's no default display.
    public static var `default`: Settings? {
        gtk_settings_get_default().map { Settings($0) }
    }

    /// Whether the application prefers the dark variant of the GTK theme.
    ///
    /// Applies to all of the application's windows.
    @GObjectProperty(named: "gtk-application-prefer-dark-theme")
    public var applicationPreferDarkTheme: Bool
}
