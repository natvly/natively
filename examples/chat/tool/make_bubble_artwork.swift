import AppKit

// Original example artwork. This offline asset generator is not a renderer used
// by Natively. Existing native decoration owners stretch the resulting images.
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "examples/chat/assets"
let directory = URL(fileURLWithPath: output)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

let palettes: [(String, UInt32)] = [
    ("incoming_light", 0xFFFFFF), ("outgoing_light", 0xD8FCD2),
    ("incoming_dark", 0x232626), ("outgoing_dark", 0x154D38),
]

for (palette, color) in palettes {
    for side in ["left", "right"] {
        let context = CGContext(data: nil, width: 144, height: 108,
            bitsPerComponent: 8, bytesPerRow: 144 * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: 108)
        context.scaleBy(x: 3, y: -3)
        if side == "left" {
            context.translateBy(x: 48, y: 0)
            context.scaleBy(x: -1, y: 1)
        }

        let path = CGMutablePath()
        path.move(to: CGPoint(x: 16, y: 0))
        path.addLine(to: CGPoint(x: 26, y: 0))
        path.addCurve(to: CGPoint(x: 42, y: 16), control1: CGPoint(x: 34.837, y: 0), control2: CGPoint(x: 42, y: 7.163))
        path.addLine(to: CGPoint(x: 42, y: 22))
        path.addCurve(to: CGPoint(x: 48, y: 36), control1: CGPoint(x: 42, y: 28), control2: CGPoint(x: 43, y: 32))
        path.addCurve(to: CGPoint(x: 36, y: 33), control1: CGPoint(x: 43, y: 36), control2: CGPoint(x: 39, y: 35))
        path.addCurve(to: CGPoint(x: 26, y: 36), control1: CGPoint(x: 33, y: 35), control2: CGPoint(x: 30, y: 36))
        path.addLine(to: CGPoint(x: 16, y: 36))
        path.addCurve(to: CGPoint(x: 0, y: 20), control1: CGPoint(x: 7.163, y: 36), control2: CGPoint(x: 0, y: 28.837))
        path.addLine(to: CGPoint(x: 0, y: 16))
        path.addCurve(to: CGPoint(x: 16, y: 0), control1: CGPoint(x: 0, y: 7.163), control2: CGPoint(x: 7.163, y: 0))
        path.closeSubpath()

        context.setFillColor(red: CGFloat((color >> 16) & 255) / 255,
            green: CGFloat((color >> 8) & 255) / 255,
            blue: CGFloat(color & 255) / 255, alpha: 1)
        context.addPath(path)
        context.fillPath()
        let image = NSBitmapImageRep(cgImage: context.makeImage()!)
        try image.representation(using: .png, properties: [:])!
            .write(to: directory.appendingPathComponent("bubble_\(palette)_\(side).png"))
    }
}
