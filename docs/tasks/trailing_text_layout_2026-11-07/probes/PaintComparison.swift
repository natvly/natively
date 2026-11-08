import AppKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
let cases = [(1, "Latin"), (5, "Multiline"), (9, "Arabic"), (13, "Mixed direction"),
             (17, "Emoji"), (21, "Trailing newline")]
let images = cases.map { index, title in
    (title,
     NSImage(contentsOf: directory.appendingPathComponent("paint-\(index)-label.png"))!,
     NSImage(contentsOf: directory.appendingPathComponent("paint-\(index)-textview.png"))!)
}
let heights = images.map { max($0.1.size.height / $0.1.size.width,
                              $0.2.size.height / $0.2.size.width) * 360 + 36 }
let canvas = NSImage(size: NSSize(width: 780, height: heights.reduce(36, +)))
canvas.lockFocus()
NSColor.white.setFill()
NSRect(origin: .zero, size: canvas.size).fill()
let style: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 14),
                                          .foregroundColor: NSColor.black]
"Current top-aligned label                      Read-only native text view".draw(
    at: NSPoint(x: 18, y: canvas.size.height - 25), withAttributes: style)
var top = canvas.size.height - 36
for (index, row) in images.enumerated() {
    row.0.draw(at: NSPoint(x: 18, y: top - 18), withAttributes: style)
    for (column, source) in [row.1, row.2].enumerated() {
        let height = source.size.height / source.size.width * 360
        let x = CGFloat(18 + column * 390)
        let y = top - 30 - height
        let destination = NSRect(x: x, y: y, width: 360, height: height)
        source.draw(in: destination)
    }
    top -= heights[index]
}
canvas.unlockFocus()
let bitmap = NSBitmapImageRep(data: canvas.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(
    to: URL(fileURLWithPath: CommandLine.arguments[2]))
