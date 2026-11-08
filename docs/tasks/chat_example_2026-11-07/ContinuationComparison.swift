// Produces point-scale evidence crops; never modifies source assets or captures.
import AppKit
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let evidence = root.appendingPathComponent("docs/tasks/chat_example_2026-11-07/evidence/continuation")
let oldEvidence = root.appendingPathComponent("docs/tasks/chat_example_2026-11-07/evidence/composer-sizing")
let width = 460
let rowHeight = 115
let dark = CommandLine.arguments.contains("--dark")
let entries: [(String, URL, CGRect, CGFloat)] = [
    ("Reference · 430 logical points", oldEvidence.appendingPathComponent("target.png"), CGRect(x: 0, y: 44, width: 430, height: 80), 1),
    ("Supplied before · 430 logical points", oldEvidence.appendingPathComponent("supplied-before.png"), CGRect(x: 0, y: 40, width: 430, height: 80), 1),
    ("iOS after · 440 logical points", evidence.appendingPathComponent("ios-appearance/1F0D6A27-046B-4691-BCAA-013984713C68.png"), CGRect(x: 0, y: 2568, width: 1320, height: 240), 3),
    ("Android after · 426.7 logical points", evidence.appendingPathComponent("android-appearance/android-light-final-empty-hidden.png"), CGRect(x: 0, y: 2586, width: 1280, height: 240), 3),
]
let darkEntries: [(String, URL, CGRect, CGFloat)] = [
    ("Dark reference · 430 logical points", URL(fileURLWithPath: "/Users/binemmanuel/Downloads/Screenshot 2026-11-06 at 12.18.08.png"), CGRect(x: 0, y: 2508, width: 1290, height: 240), 3),
    ("iOS after · 440 logical points", evidence.appendingPathComponent("ios-appearance/734223B4-3BB5-4BD6-B62B-F92068ECE7FB.png"), CGRect(x: 0, y: 2568, width: 1320, height: 240), 3),
    ("Android after · 426.7 logical points", evidence.appendingPathComponent("android-appearance/android-dark-final-empty-hidden.png"), CGRect(x: 0, y: 2586, width: 1280, height: 240), 3),
]
let comparison = dark ? darkEntries : entries

let context = CGContext(
    data: nil, width: width, height: comparison.count * rowHeight,
    bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
context.setFillColor(CGColor(gray: 0.94, alpha: 1))
context.fill(CGRect(x: 0, y: 0, width: width, height: comparison.count * rowHeight))
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

for (index, entry) in comparison.enumerated() {
    let (label, file, bounds, scale) = entry
    let source = CGImageSourceCreateWithURL(file as CFURL, nil)!
    let original = CGImageSourceCreateImageAtIndex(source, 0, nil)!
    let crop = original.cropping(to: bounds)!
    let bottom = CGFloat((comparison.count - index - 1) * rowHeight)
    context.draw(crop, in: CGRect(x: 10, y: bottom + 5, width: bounds.width / scale, height: bounds.height / scale))
    (label as NSString).draw(at: CGPoint(x: 10, y: bottom + 90), withAttributes: [
        .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.black,
    ])
}

NSGraphicsContext.restoreGraphicsState()
let output = evidence.appendingPathComponent(dark ? "comparison/composer-dark.png" : "comparison/composer-light.png")
let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
precondition(CGImageDestinationFinalize(destination))
print(output.path)
