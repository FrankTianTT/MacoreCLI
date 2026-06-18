import CoreGraphics
import ImageIO
import Foundation

// MARK: - Image Loading

/// Load a CGImage from a file path.
public func loadCGImage(from path: String) throws -> CGImage {
    let url = URL(fileURLWithPath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else {
        throw MacoreError.invalidInput("Cannot load image from: \(path)")
    }
    return image
}

// MARK: - Dummy Image for Warm-Up

/// Create a minimal 1×1 image used to warm up Vision models on the NPU.
public func createDummyImage() throws -> CGImage {
    let width = 1, height = 1, bpp = 4
    var pixels: [UInt8] = [0, 0, 0, 0]
    guard let ctx = CGContext(
        data: &pixels, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: width * bpp,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ), let img = ctx.makeImage() else {
        throw MacoreError.internalError("Failed to create dummy CGImage.")
    }
    return img
}
