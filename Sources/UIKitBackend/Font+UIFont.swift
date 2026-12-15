@_spi(Backends) import SwiftCrossUI
import UIKit

extension Font.Resolved {
    var uiFont: UIFont {
        let uiFont: UIFont
        let weight: UIFont.Weight =
            switch weight {
                case .ultraLight:
                    .ultraLight
                case .thin:
                    .thin
                case .light:
                    .light
                case .regular:
                    .regular
                case .medium:
                    .medium
                case .semibold:
                    .semibold
                case .bold:
                    .bold
                case .heavy:
                    .heavy
                case .black:
                    .black
            }

        switch identifier.kind {
            case .system:
                switch design {
                    case .monospaced:
                        uiFont = .monospacedSystemFont(ofSize: CGFloat(pointSize), weight: weight)
                    case .default:
                        uiFont = .systemFont(ofSize: CGFloat(pointSize), weight: weight)
                }
            case .custom(let family, _):
                let descriptor = UIFontDescriptor(fontAttributes: [
                    .family: family,
                    .traits: [UIFontDescriptor.TraitKey.weight: weight],
                ])
                // UIFont(descriptor:size:) never fails, so check that the
                // family was actually found before using the matched font.
                let font = UIFont(descriptor: descriptor, size: CGFloat(pointSize))
                if font.familyName == family {
                    uiFont = font
                } else {
                    uiFont = .systemFont(ofSize: CGFloat(pointSize), weight: weight)
                }
        }

        if isItalic {
            let descriptor = uiFont.fontDescriptor.withSymbolicTraits(.traitItalic)
            return UIFont(
                descriptor: descriptor ?? uiFont.fontDescriptor,
                size: CGFloat(pointSize)
            )
        } else {
            return uiFont
        }
    }
}
