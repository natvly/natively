import AppKit
import CryptoKit

// Usage: swift assemble_review.swift recipe.json output.jpg manifest.json
// Rectangles are source pixel coordinates from the top left. Pixels are cropped
// and scaled only; the label band is outside the captured content.
_ = NSApplication.shared
let arguments = CommandLine.arguments
precondition(arguments.count == 4, "recipe.json output.jpg manifest.json")
let recipeURL = URL(fileURLWithPath: arguments[1])
let recipe = try JSONSerialization.jsonObject(with: Data(contentsOf: recipeURL)) as! [String: Any]
let items = recipe["items"] as! [[String: Any]]
let columns = recipe["columns"] as! Int
let width = recipe["cellWidth"] as! Int
let height = recipe["cellHeight"] as! Int
let band = 34
let rows = (items.count + columns - 1) / columns
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: columns * width,
  pixelsHigh: rows * (height + band), bitsPerSample: 8, samplesPerPixel: 4,
  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.current = graphics
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: bitmap.pixelsWide, height: bitmap.pixelsHigh).fill()
var records: [[String: Any]] = []
for (index, item) in items.enumerated() {
  let path = item["source"] as! String
  let url = URL(fileURLWithPath: path)
  let data = try Data(contentsOf: url)
  let source = NSBitmapImageRep(data: data)!.cgImage!
  let crop = item["crop"] as! [Int]
  let rectangle = CGRect(x: crop[0], y: crop[1], width: crop[2], height: crop[3])
  precondition(CGRect(x: 0, y: 0, width: source.width, height: source.height).contains(rectangle))
  let image = NSImage(cgImage: source.cropping(to: rectangle)!, size: NSSize(width: crop[2], height: crop[3]))
  let x = (index % columns) * width
  let y = bitmap.pixelsHigh - (index / columns + 1) * (height + band)
  let scale = min(Double(width) / Double(crop[2]), Double(height) / Double(crop[3]))
  image.draw(in: NSRect(x: Double(x), y: Double(y), width: Double(crop[2]) * scale,
    height: Double(crop[3]) * scale), from: .zero, operation: .copy, fraction: 1)
  let label = item["label"] as! String
  (label as NSString).draw(in: NSRect(x: x + 5, y: y + height + 3, width: width - 10, height: band - 4),
    withAttributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.black])
  records.append(["source": path, "sha256": SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined(),
    "sourcePixels": [source.width, source.height], "crop": crop, "label": label,
    "displayedPixels": [Double(crop[2]) * scale, Double(crop[3]) * scale]])
}
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.88])!
  .write(to: URL(fileURLWithPath: arguments[2]))
try JSONSerialization.data(withJSONObject: ["recipe": arguments[1], "items": records], options: [.prettyPrinted, .sortedKeys])
  .write(to: URL(fileURLWithPath: arguments[3]))
