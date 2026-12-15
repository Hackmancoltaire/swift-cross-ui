@_spi(Backends) import SwiftCrossUI
import UWP
import WinUI

extension WinUIBackend: BackendFeatures.TextFields {
    public func createTextField() -> Widget {
        let textField = TextBox()
        textField.textChanged.addHandler { [weak internalState] _, _ in
            guard let internalState else { return }
            internalState.textFieldChangeActions[ObjectIdentifier(textField)]?(textField.text)
        }
        textField.keyUp.addHandler { [weak internalState] _, event in
            guard let internalState else { return }

            if event?.key == .enter {
                internalState.textFieldSubmitActions[ObjectIdentifier(textField)]?()
            }
        }
        return textField
    }

    public func updateTextField(
        _ textField: Widget,
        placeholder: String,
        environment: EnvironmentValues,
        onChange: @escaping (String) -> Void,
        onSubmit: @escaping () -> Void
    ) {
        let textField = textField as! TextBox
        textField.placeholderText = placeholder
        internalState.textFieldChangeActions[ObjectIdentifier(textField)] = onChange
        internalState.textFieldSubmitActions[ObjectIdentifier(textField)] = onSubmit
        environment.apply(to: textField)
        environment.textFieldStyle.kind.apply(to: textField)

        updateInputScope(of: textField, textContentType: environment.textContentType)
    }

    public func setContent(ofTextField textField: Widget, to content: String) {
        (textField as! TextBox).text = content
    }

    public func getContent(ofTextField textField: Widget) -> String {
        (textField as! TextBox).text
    }
}

extension TextFieldStyle.Kind {
    /// The theme resources that style a text box's background and border in
    /// its various states.
    private static let backgroundAndBorderResourceKeys = [
        "TextControlBackgroundPointerOver",
        "TextControlBackgroundFocused",
        "TextControlBackgroundDisabled",
        "TextControlBorderBrush",
        "TextControlBorderBrushPointerOver",
        "TextControlBorderBrushFocused",
        "TextControlBorderBrushDisabled",
    ]

    /// Applies the style to a text box, or removes a previously applied style.
    @MainActor
    fileprivate func apply(to textBox: TextBox) {
        guard let resources = textBox.resources else { return }

        switch self {
            case .automatic:
                try? textBox.clearValue(WinUI.Control.backgroundProperty)
                try? textBox.clearValue(WinUI.Control.borderBrushProperty)
                try? textBox.clearValue(WinUI.Control.borderThicknessProperty)
                for key in Self.backgroundAndBorderResourceKeys where resources.hasKey(key) {
                    resources.remove(key)
                }
            case .plain:
                let transparentBrush = SolidColorBrush(UWP.Color.transparent)
                textBox.background = transparentBrush
                textBox.borderBrush = transparentBrush
                textBox.borderThickness = Thickness.null
                // Overriding the theme resources removes the background and
                // border in the pointer over, focused and disabled states too.
                for key in Self.backgroundAndBorderResourceKeys {
                    _ = resources.insert(key, transparentBrush)
                }
        }
    }
}
