@_spi(Backends) import SwiftCrossUI
import WinUI
import Foundation

// swiftlint:disable force_try
extension WinUIBackend: BackendFeatures.Images {
    public var requiresImageUpdateOnScaleFactorChange: Bool { false }

    public func createImageView() -> Widget {
        WinUI.Image()
    }

    public func updateImageView(
        _ imageView: Widget,
        rgbaData: [UInt8],
        width: Int,
        height: Int,
        targetWidth: Int,
        targetHeight: Int,
        dataHasChanged: Bool,
        environment: EnvironmentValues
    ) {
        // The bitmap only depends on the image data. The image view takes care
        // of scaling it to the target size.
        guard dataHasChanged else {
            return
        }

        let imageView = imageView as! WinUI.Image
        let bitmap = WriteableBitmap(Int32(width), Int32(height))
        let buffer = UnsafeMutableRawPointer(try! bitmap.pixelBuffer.buffer!)
        let pixelCount = min(Int(bitmap.pixelBuffer.length), rgbaData.count) / 4

        // Convert RGBA to BGRA while copying into the bitmap, and apply janky
        // transparency fix until we figure out how to fix WinUI image blending
        // (non-black transparent pixels just don't seem to get blended at all,
        // or at least pixels that are white enough, haven't tested many colours).
        //
        // Each pixel is handled as a single little-endian 32-bit word
        // (R | G << 8 | B << 16 | A << 24), and we use a `while` loop because
        // `for-in` loops over ranges are slow in debug builds.
        rgbaData.withUnsafeBytes { source in
            var index = 0
            while index < pixelCount {
                let offset = index * 4
                let rgba = source.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                let bgra: UInt32
                if rgba >> 24 == 0 {
                    // If transparent, make the pixel black (this is the janky
                    // blending fix).
                    bgra = 0
                } else {
                    // Swap R and B (RGBA to BGRA)
                    bgra = (rgba & 0xFF00_FF00) | ((rgba & 0xFF) << 16) | ((rgba >> 16) & 0xFF)
                }
                buffer.storeBytes(of: bgra, toByteOffset: offset, as: UInt32.self)
                index += 1
            }
        }

        imageView.source = bitmap
    }
}
