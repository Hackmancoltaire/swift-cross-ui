import CGtk
import Gtk
@_spi(Backends) import SwiftCrossUI

extension GtkBackend: BackendFeatures.TextFields {
    public func createTextField() -> Widget {
        Entry()
    }

    public func updateTextField(
        _ textField: Widget,
        placeholder: String,
        environment: EnvironmentValues,
        onChange: @escaping (String) -> Void,
        onSubmit: @escaping () -> Void
    ) {
        let textField = textField as! Entry
        textField.sensitive = environment.isEnabled
        textField.placeholderText = placeholder
        textField.changed = { widget in
            onChange(widget.text)
        }
        textField.activate = { _ in
            onSubmit()
        }

        var properties = Self.cssProperties(for: environment, isControl: true)
        if environment.textFieldStyle.kind == .plain {
            // Application-priority CSS takes precedence over the theme's rules
            // for other states (such as focus), so these apply in every state.
            properties.append(contentsOf: [
                CSSProperty(key: "background", value: "none"),
                CSSProperty(key: "border", value: "none"),
                CSSProperty(key: "box-shadow", value: "none"),
                CSSProperty(key: "outline", value: "none"),
                CSSProperty(key: "min-height", value: "0"),
                CSSProperty(key: "padding", value: "0"),
            ])
        }
        textField.css.set(properties: properties, clear: true)
    }

    public func setContent(ofTextField textField: Widget, to content: String) {
        let textField = textField as! Entry
        textField.withBlockedSignal(named: "changed") {
            textField.text = content
        }
    }

    public func getContent(ofTextField textField: Widget) -> String {
        (textField as! Entry).text
    }
}
