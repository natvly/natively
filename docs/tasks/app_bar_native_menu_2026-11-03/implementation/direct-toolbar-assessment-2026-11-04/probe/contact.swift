import AppKit
import Foundation

let config =
  try JSONSerialization.jsonObject(
    with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String: String]]
let width: CGFloat = 1100
let rowHeight: CGFloat = 200
let canvas = NSImage(size: NSSize(width: width, height: CGFloat(config.count) * rowHeight))
canvas.lockFocus()
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: width, height: CGFloat(config.count) * rowHeight).fill()
for (index, row) in config.enumerated() {
  let image = NSImage(contentsOfFile: row["file"]!)!
  let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
  let crop = cg.cropping(
    to: CGRect(x: 0, y: Int(row["y"] ?? "160")!, width: cg.width, height: 180))!
  let y = CGFloat(config.count - index - 1) * rowHeight
  (row["label"]! as NSString).draw(
    at: NSPoint(x: 15, y: y + 172),
    withAttributes: [
      .font: NSFont.systemFont(ofSize: 18, weight: .semibold), .foregroundColor: NSColor.black,
    ])
  NSImage(cgImage: crop, size: NSSize(width: cg.width, height: 180)).draw(
    in: NSRect(x: 0, y: y + 8, width: width, height: 150))
}
canvas.unlockFocus()
let data = NSBitmapImageRep(data: canvas.tiffRepresentation!)!.representation(
  using: .png, properties: [:])!
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
