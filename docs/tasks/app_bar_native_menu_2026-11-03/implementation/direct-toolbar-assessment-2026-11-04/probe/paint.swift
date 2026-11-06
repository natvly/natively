import AppKit
import Foundation

let rows =
  try JSONSerialization.jsonObject(
    with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String: String]]
for row in rows {
  let file = row["file"]!
  let image = NSImage(contentsOfFile: file)!.cgImage(
    forProposedRect: nil, context: nil, hints: nil)!
  let w = image.width
  let h = image.height
  var pixels = [UInt8](repeating: 0, count: w * h * 4)
  let colorSpace = CGColorSpaceCreateDeviceRGB()
  let context = CGContext(
    data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
  let dark = row["label"]!.contains("dark")
  let avatar = row["label"]!.contains("-2-") || row["label"]!.contains("-3-")
  let trailing = row["label"]!.contains("-1-") || row["label"]!.contains("-3-")
  let scale = Double(w) / 440
  let xs: [Double] =
    trailing ? (avatar ? [316, 374] : [324, 378]) : (avatar ? [24, 82] : [24, 78])
  var output = [String]()
  for startX in xs {
    var left = w
    var right = -1
    var top = h
    var bottom = -1
    for y in Int(70 * scale)..<Int(98 * scale) {
      for x in Int((startX + 4) * scale)..<Int((startX + (avatar ? 38 : 34)) * scale) {
        let p = 4 * (y * w + x)
        let rgb = [Int(pixels[p]), Int(pixels[p + 1]), Int(pixels[p + 2])]
        let found =
          avatar ? rgb.max()! - rgb.min()! > 45 : (dark ? rgb.min()! > 210 : rgb.max()! < 75)
        if found {
          left = min(left, x)
          right = max(right, x)
          top = min(top, y)
          bottom = max(bottom, y)
        }
      }
    }
    output.append(
      "local x=\(Double(left)/scale-startX),y=\(Double(top)/scale-66),width=\(Double(right-left+1)/scale),height=\(Double(bottom-top+1)/scale)"
    )
  }
  print("\(row["label"]!): \(output)")
}
