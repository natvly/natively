// Rasterizes the licensed Phosphor rounded, peeled-corner sticker on both platforms.
// The native IconButton retains interaction, feedback and accessibility.
import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let output = root.appendingPathComponent("examples/chat/assets/icons")
let source = NSImage(contentsOf: output.appendingPathComponent("sticker.svg"))!

for (name, rgb): (String, UInt32) in [("light", 0x0A0A0A), ("dark", 0xFAFAFA)] {
    let context = CGContext(
        data: nil, width: 60, height: 60, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    source.draw(in: CGRect(x: -6, y: -6, width: 72, height: 72))
    context.setBlendMode(.sourceIn)
    context.setFillColor(CGColor(
        red: CGFloat((rgb >> 16) & 255) / 255,
        green: CGFloat((rgb >> 8) & 255) / 255,
        blue: CGFloat(rgb & 255) / 255,
        alpha: 1
    ))
    context.fill(CGRect(x: 0, y: 0, width: 60, height: 60))
    NSGraphicsContext.restoreGraphicsState()

    let url = output.appendingPathComponent("sticker-\(name).png")
    let destination = CGImageDestinationCreateWithURL(
        url as CFURL, UTType.png.identifier as CFString, 1, nil
    )!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
    print(url.path)
}
