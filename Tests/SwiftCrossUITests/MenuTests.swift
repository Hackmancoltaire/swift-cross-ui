import Testing

import DummyBackend
@testable @_spi(Backends) import SwiftCrossUI

@Suite("Menu tests")
struct MenuTests {
    @MainActor
    @Test(
        "Ensure buttons encode to menu items correctly",
        .bug("https://github.com/moreSwift/swift-cross-ui/issues/747")
    )
    func buttonMenuItemEncoding() throws {
        let labels = [
            "Button1",
            "Button2"
        ]
        let view = Menu("Menu") {
            Button(labels[0]) {}
            Button(action: {}) {
                Text(labels[1])
            }
        }

        let node = ViewGraphHelpers.committedNode(for: view)

        let button = try #require(node.widget as? DummyBackend.SimpleButton)
        let menu = try #require(button.menu)
        for (i, item) in menu.content.items.enumerated() {
            switch item {
                case .button(let label, let action):
                    #expect(label == labels[i])
                    #expect(action != nil)
                default:
                    Issue.record("Expected button, got \(item)")
            }
        }
    }

    @MainActor
    @Test("Ensure keyboard shortcuts are attached to menu items")
    func keyboardShortcutMenuItemEncoding() throws {
        let view = Menu("Menu") {
            Button("Button") {}
                .keyboardShortcut(KeyboardShortcut("B"))
            Toggle("Toggle", isOn: Binding(get: { false }, set: { _ in }))
                .keyboardShortcut(KeyboardShortcut("t", shift: true))
                .disabled()
        }

        let node = ViewGraphHelpers.committedNode(for: view)

        let button = try #require(node.widget as? DummyBackend.SimpleButton)
        let menu = try #require(button.menu)
        try #require(menu.content.items.count == 2)
        let buttonItem = menu.content.items[0]
        let toggleItem = menu.content.items[1]

        guard case .shortcut(.button(let label, _), let shortcut) = buttonItem else {
            Issue.record("Expected button with shortcut, got \(buttonItem)")
            return
        }
        #expect(label == "Button")
        #expect(shortcut == KeyboardShortcut("b"))

        guard
            case .modifiedEnvironment(.shortcut(.toggle(let label, _, _), let shortcut), _) =
            toggleItem
        else {
            Issue.record("Expected toggle with shortcut, got \(toggleItem)")
            return
        }
        #expect(label == "Toggle")
        #expect(shortcut == KeyboardShortcut("t", shift: true))
    }
}
