import DefaultBackend
import SwiftCrossUI

#if canImport(SwiftBundlerRuntime)
    import SwiftBundlerRuntime
#endif

@main
@HotReloadable
struct RichTextApp: App {
    @State var width = 400
    @State var clickedLink: String?

    let links = ["SwiftCrossUI", "backends", "examples"]

    var runs: [RichTextRun] {
        [
            RichTextRun("Rich text mixes "),
            RichTextRun("bold", isBold: true),
            RichTextRun(", "),
            RichTextRun("italic", isItalic: true),
            RichTextRun(" and "),
            RichTextRun("colored", color: .orange),
            RichTextRun(" runs in a single paragraph, wrapped by the native text view of "),
            RichTextRun("each backend", isBold: true, isItalic: true),
            RichTextRun(". Runs can also be links: "),
            RichTextRun(links[0], color: .blue, link: 0),
            RichTextRun(", "),
            RichTextRun(links[1], color: .blue, link: 1),
            RichTextRun(" and "),
            RichTextRun(links[2], color: .blue, link: 2),
            RichTextRun("."),
        ]
    }

    var body: some Scene {
        WindowGroup("Rich text") {
            #hotReloadable {
                VStack(alignment: .leading) {
                    HStack {
                        Text("Width: \(width)")
                        #if !os(tvOS)
                            Slider(value: $width, in: 100...600)
                                .frame(maxWidth: 200)
                        #endif
                    }

                    RichText(runs) { link in
                        clickedLink = links[link]
                    }
                    .frame(width: Double(width), alignment: .leading)

                    RichText(runs) { link in
                        clickedLink = links[link]
                    }
                    .font(.title3)
                    .frame(width: Double(width), alignment: .leading)

                    Text("Clicked link: \(clickedLink ?? "none")")
                }
                .padding(10)
            }
        }
        .defaultSize(width: 700, height: 400)
    }
}
