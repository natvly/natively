import AppKit

// Original diagnostic artwork, not an extracted reference bubble.
let size = 28
let image = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
    isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: size * 4, bitsPerPixel: 32
)!
for y in 0..<size {
    for x in 0..<size {
        var color: [Int] = [0, 0, 0, 0]
        if x > 0 && x < 27 && y > 0 && y < 27 {
            color = [0, 255, 0, 255]
            if x <= 10 && y <= 10 { color = [255, 0, 0, 255] }
            if x <= 10 && y >= 17 { color = [0, 0, 255, 255] }
        }
        if (y == 0 && (11...16).contains(x)) || (x == 0 && (11...16).contains(y)) {
            color = [0, 0, 0, 255]
        }
        image.setPixel(&color, atX: x, y: y)
    }
}
try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
