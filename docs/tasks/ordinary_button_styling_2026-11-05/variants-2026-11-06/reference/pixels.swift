import AppKit

// Evidence only. Report colored painted bounds, independently of native frames.
// Arguments: image color region(x,y,width,height) label. Coordinates use top-left pixels.
let a = Array(CommandLine.arguments.dropFirst())
let image = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: a[0])))!
let rect = a[2].split(separator: ",").map { Int($0)! }
var xs: [Int] = []
var ys: [Int] = []
for y in rect[1]..<min(image.pixelsHigh, rect[1] + rect[3]) {
    for x in rect[0]..<min(image.pixelsWide, rect[0] + rect[2]) {
        let c = image.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
        let r = c.redComponent, g = c.greenComponent, b = c.blueComponent
        let match = a[1] == "green" ? g > 0.6 && g > r + 0.25 && g > b + 0.25 :
            a[1] == "red" ? r > 0.6 && r > g + 0.25 && r > b + 0.25 : b > 0.6 && b > r + 0.25 && b > g + 0.25
        if match { xs.append(x); ys.append(y) }
    }
}
if let x = xs.min(), let y = ys.min(), let maxX = xs.max(), let maxY = ys.max() {
    print("\(a[3]): \(a[1]) [\(x),\(y),\(maxX - x + 1),\(maxY - y + 1)] pixels=\(xs.count)")
} else { print("\(a[3]): no \(a[1]) painted pixels") }
