extension View {
    /// Sets the style of text fields within this view.
    ///
    /// - Parameter style: The text field style to use.
    /// - Returns: A view with the given text field style.
    public func textFieldStyle(_ style: TextFieldStyle) -> some View {
        EnvironmentModifier(self) { environment in
            environment.with(\.textFieldStyle, style)
        }
    }
}
