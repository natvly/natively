import AppKit

// Evidence only: crop original native screenshots and label a comparison sheet.
let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 3, (arguments.count - 1) % 2 == 0 else {
    fatalError("output followed by label/image pairs required")
}
let columns = (arguments.count - 1) / 2
let width = 420
let height = 660
let canvas = NSImage(size: NSSize(width: width * columns, height: height))
canvas.lockFocus()
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: width * columns, height: height).fill()
for index in 0..<columns {
    let label = arguments[index * 2 + 1]
    let image = NSImage(contentsOfFile: arguments[index * 2 + 2])!
    let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
    let sourceWidth = CGFloat(bitmap.pixelsWide)
    let sourceHeight = CGFloat(bitmap.pixelsHigh)
    image.size = NSSize(width: sourceWidth, height: sourceHeight)
    let cropHeight = min(sourceHeight, 1950)
    image.draw(in: NSRect(x: CGFloat(index * width), y: 0, width: CGFloat(width), height: CGFloat(height - 30)),
        from: NSRect(x: 0, y: sourceHeight - cropHeight, width: sourceWidth, height: cropHeight),
        operation: .copy, fraction: 1)
    (label as NSString).draw(at: NSPoint(x: index * width + 8, y: height - 24),
        withAttributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.black])
}
canvas.unlockFocus()
let output = NSBitmapImageRep(data: canvas.tiffRepresentation!)!
try output.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[0]))
