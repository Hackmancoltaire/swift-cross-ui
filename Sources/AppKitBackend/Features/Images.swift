import AppKit
@_spi(Backends) import SwiftCrossUI

extension AppKitBackend: BackendFeatures.Images {
    public var requiresImageUpdateOnScaleFactorChange: Bool { false }

    public func createImageView() -> Widget {
        let imageView = NSImageView()
        imageView.imageScaling = .scaleAxesIndependently
        return imageView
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
        guard dataHasChanged else {
            return
        }

        let imageView = imageView as! NSImageView
        let bytesPerRow = 4 * width
        guard width > 0, height > 0, rgbaData.count >= bytesPerRow * height else {
            return
        }

        // Create the image directly from the pixel array rather than drawing
        // it into a bitmap context, which would copy the pixels twice (once
        // when passing the array as an inout pointer, and again in
        // `makeImage`). The data provider keeps the array alive for as long as
        // the image needs it.
        let pixelBuffer = Unmanaged.passRetained(ImagePixelBuffer(rgbaData))
        let baseAddress = pixelBuffer.takeUnretainedValue().baseAddress
        guard
            let provider = CGDataProvider(
                dataInfo: pixelBuffer.toOpaque(),
                data: baseAddress,
                size: bytesPerRow * height,
                releaseData: { info, _, _ in
                    Unmanaged<ImagePixelBuffer>.fromOpaque(info!).release()
                }
            )
        else {
            pixelBuffer.release()
            return
        }

        guard
            let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
            )
        else {
            return
        }

        imageView.image = NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    }
}

/// Keeps an image's pixel data alive while a `CGDataProvider` reads from it.
private final class ImagePixelBuffer {
    /// The pixel data. Never mutated, so its storage doesn't move.
    let bytes: [UInt8]

    /// The address of the first byte of ``bytes``.
    var baseAddress: UnsafeRawPointer {
        bytes.withUnsafeBytes { $0.baseAddress! }
    }

    init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }
}
