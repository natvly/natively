// Rasterizes the existing licensed Material done_all glyph for iOS Image.asset.
// Google Material Icons, CC BY 4.0; see the accompanying asset attribution.
// Run from the repository root. This does not alter the font or wallpapers.
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let fontURL = root.appendingPathComponent(
    "packages/natively_widgets/assets/MaterialIcons-Regular.otf"
)
let output = root.appendingPathComponent("examples/chat/assets/icons")
let provider = CGDataProvider(url: fontURL as CFURL)!
let font = CTFontCreateWithGraphicsFont(CGFont(provider)!, 42, nil, nil)
var character: UniChar = 0xe1f7
var glyph: CGGlyph = 0
precondition(CTFontGetGlyphsForCharacters(font, &character, &glyph, 1))

let bounds = CTFontGetBoundingRectsForGlyphs(font, .default, &glyph, nil, 1)
var position = CGPoint(
    x: (42 - bounds.width) / 2 - bounds.minX,
    y: (42 - bounds.height) / 2 - bounds.minY
)
let variants: [(String, UInt32)] = [
    ("light", 0x5B6659),
    ("dark", 0xA6AAA7),
    ("read-light", 0x027BFB),
    ("read-dark", 0x53BDEA)
]

for (name, rgb) in variants {
    let context = CGContext(
        data: nil, width: 42, height: 42, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(CGColor(
        red: CGFloat((rgb >> 16) & 255) / 255,
        green: CGFloat((rgb >> 8) & 255) / 255,
        blue: CGFloat(rgb & 255) / 255,
        alpha: 1
    ))
    CTFontDrawGlyphs(font, &glyph, &position, 1, context)

    let url = output.appendingPathComponent("done-all-\(name).png")
    let destination = CGImageDestinationCreateWithURL(
        url as CFURL, UTType.png.identifier as CFString, 1, nil
    )!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
    print(url.path)
}
