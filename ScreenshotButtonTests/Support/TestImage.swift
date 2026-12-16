import CoreGraphics
import Testing

/// Small solid-color images for tests that check which pixels a cut returns.
enum TestImage {
    struct Pixel: Equatable {
        let red: UInt8
        let green: UInt8
        let blue: UInt8

        static let red = Pixel(red: 255, green: 0, blue: 0)
        static let blue = Pixel(red: 0, green: 0, blue: 255)
    }

    /// Blue everywhere except a red block, given in pixels from the top left.
    static func blue(width: Int, height: Int, redBlock: CGRect) throws -> CGImage {
        let context = try makeContext(width: width, height: height)
        context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(
            CGRect(
                x: redBlock.minX, y: CGFloat(height) - redBlock.maxY,
                width: redBlock.width, height: redBlock.height))
        return try #require(context.makeImage())
    }

    /// Every distinct color in the image.
    static func colors(in image: CGImage) throws -> [Pixel] {
        let context = try makeContext(width: image.width, height: image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        var found: [Pixel] = []
        for index in 0..<(image.width * image.height) {
            let pixel = Pixel(
                red: bytes[index * 4], green: bytes[index * 4 + 1], blue: bytes[index * 4 + 2])
            if !found.contains(pixel) { found.append(pixel) }
        }
        return found
    }

    private static func makeContext(width: Int, height: Int) throws -> CGContext {
        try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    }
}
