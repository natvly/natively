import AppKit

// Evidence-only colored-glyph bounds, in screenshot pixels. No framework calls.
for path in CommandLine.arguments.dropFirst() {
    let bitmap = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: path)))!
    var rows: [(Int, Int, Int)] = []
    for y in 0..<min(bitmap.pixelsHigh, 2400) {
        var xs: [Int] = []
        for x in 0..<bitmap.pixelsWide {
            guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
            if color.redComponent > 0.7 && color.greenComponent < 0.2 && color.blueComponent < 0.2 { xs.append(x) }
        }
        if let first = xs.first, let last = xs.last { rows.append((y, first, last)) }
    }
    var groups: [[Int]] = []
    for (y, minX, maxX) in rows {
        if let last = groups.last, y <= last[3] + 2 {
            groups[groups.count - 1] = [min(last[0], minX), last[1], max(last[2], maxX), y]
        } else { groups.append([minX, y, maxX, y]) }
    }
    let result: [String: Any] = ["path": path, "pixelSize": [bitmap.pixelsWide, bitmap.pixelsHigh],
        "redPaintBounds": groups.map { ["x": $0[0], "y": $0[1], "width": $0[2] - $0[0] + 1, "height": $0[3] - $0[1] + 1] }]
    print(String(data: try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]), encoding: .utf8)!)
}
