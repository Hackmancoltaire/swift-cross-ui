import DefaultBackend
import SwiftCrossUI

#if canImport(SwiftBundlerRuntime)
    import SwiftBundlerRuntime
#endif

@main
@HotReloadable
struct FlowApp: App {
    @State var width = 300
    @State var tags = [
        "Swift",
        "Cross-platform",
        "UI",
        "AppKit",
        "UIKit",
        "GTK",
        "WinUI",
        "Declarative",
        "Layout",
        "State",
        "Environment",
        "Bindings",
        "Views",
        "Modifiers",
        "Scenes",
        "Windows",
    ]

    var body: some Scene {
        WindowGroup("Flow") {
            #hotReloadable {
                VStack(alignment: .leading) {
                    HStack {
                        Text("Width: \(width)")
                        #if !os(tvOS)
                            Slider(value: $width, in: 100...600)
                                .frame(maxWidth: 200)
                        #endif
                    }

                    HStack {
                        Button("Add tag") {
                            tags.append("Tag \(tags.count + 1)")
                        }
                        Button("Remove tag") {
                            _ = tags.popLast()
                        }
                    }

                    Flow(spacing: 6, lineSpacing: 6) {
                        ForEach(tags, id: \.self) { tag in
                            Text(tag)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.2))
                                .cornerRadius(6)
                        }
                    }
                    .frame(width: Double(width), alignment: .leading)
                    .padding(8)
                    .background(Color.gray.opacity(0.1))

                    // Two paragraphs wrapping around a figure anchored to the
                    // first one.
                    FloatColumn(FloatColumnSpec(anchors: [nil, nil, 0])) {
                        paragraph(Self.loremIpsum)
                        paragraph(Self.loremIpsum)
                        Color.orange.frame(width: 120, height: 90)
                    }
                    .frame(width: Double(width), alignment: .leading)
                }
                .padding(10)
            }
        }
        .defaultSize(width: 700, height: 600)
    }

    static let loremIpsum = """
        Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod \
        tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim \
        veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea \
        commodo consequat.
        """

    /// A paragraph laid out a word at a time.
    func paragraph(_ text: String) -> some View {
        let words = text.split(separator: " ").map(String.init)
        return Flow(spacing: 4, lineSpacing: 2) {
            ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                Text(word)
            }
        }
    }
}
