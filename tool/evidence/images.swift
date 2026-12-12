// Native image decoding and contact sheets. Coordinates use top-left pixels.
import AppKit
import Foundation

func require(_ value: Bool, _ message: String) throws {
    if !value { throw NSError(domain: message, code: 1) }
}

func bitmap(_ path: String) throws -> NSBitmapImageRep {
    guard let image = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: path))) else {
        throw NSError(domain: "Cannot decode \(path)", code: 1)
    }
    return image
}

func luminance(_ rgb: [Double]) -> Double {
    zip(rgb, [0.2126, 0.7152, 0.0722]).reduce(0) { sum, pair in
        let v = pair.0 / 255
        return sum + (v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) * pair.1
    }
}

func contrast(_ a: [Double], _ b: [Double]) -> Double {
    let x = luminance(a), y = luminance(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}

func run() throws {
    let args = Array(CommandLine.arguments.dropFirst())
    try require(args.count == 3, "Usage: swift tool/evidence/images.swift contrast|sheet CONFIG.json OUTPUT")
    let data = try Data(contentsOf: URL(fileURLWithPath: args[1]))
    guard let config = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw NSError(domain: "Invalid image configuration", code: 1)
    }
    if args[0] == "contrast" {
        var results: [[String: Any]] = []
        for region in config["regions"] as? [[String: Any]] ?? [] {
            let image = try bitmap(region["image"] as! String)
            try require(image.bitsPerSample == 8 && image.colorSpace.colorSpaceModel == .rgb && image.samplesPerPixel >= 3, "Contrast requires an 8-bit RGB screenshot")
            let r = region["rect"] as! [Int]
            try require(r.count == 4 && r[0] >= 0 && r[1] >= 0 && r[2] <= image.pixelsWide && r[3] <= image.pixelsHigh && r[2] > r[0] && r[3] > r[1], "Crop outside image")
            var counts: [String: Int] = [:], first: [String: Int] = [:]
            var position = 0
            for y in r[1]..<r[3] {
                for x in r[0]..<r[2] {
                    // Measure encoded screenshot samples, as the archived sRGB
                    // calculation did. Device RGB conversion changes the input.
                    var pixel = [UInt](repeating: 0, count: image.samplesPerPixel)
                    image.getPixel(&pixel, atX: x, y: y)
                    let key = pixel.prefix(3).map(String.init).joined(separator: ",")
                    counts[key, default: 0] += 1
                    if first[key] == nil { first[key] = position }
                    position += 1
                }
            }
            let sorted = counts.keys.sorted { counts[$0] == counts[$1] ? first[$0]! < first[$1]! : counts[$0]! > counts[$1]! }
            try require(sorted.count >= 2, "No foreground in crop")
            let a = sorted[0].split(separator: ",").map { Double($0)! }
            let b = sorted[1].split(separator: ",").map { Double($0)! }
            results.append(["label": region["label"] ?? "", "surface": a, "surfaceCount": counts[sorted[0]]!, "ink": b, "inkCount": counts[sorted[1]]!, "contrast": contrast(a,b)])
        }
        for pair in config["pairs"] as? [[String: Any]] ?? [] {
            results.append(["label": pair["label"] ?? "", "contrast": contrast(pair["foreground"] as! [Double], pair["surface"] as! [Double])])
        }
        try require(!results.isEmpty, "No contrast measurements")
        try JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: args[2]))
    } else if args[0] == "sheet" {
        let width = config["width"] as! Int, height = config["height"] as! Int
        try require(width > 0 && height > 0, "Invalid canvas")
        let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: canvas)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        let cg = context.cgContext
        for cell in config["cells"] as! [[String: Any]] {
            let source = try bitmap(cell["image"] as! String)
            var image = source.cgImage!
            if let crop = cell["crop"] as? [Int] {
                try require(crop.count == 4 && crop[0] >= 0 && crop[1] >= 0 && crop[2] > 0 && crop[3] > 0 && crop[0] + crop[2] <= source.pixelsWide && crop[1] + crop[3] <= source.pixelsHigh, "Crop outside source")
                image = image.cropping(to: CGRect(x: crop[0], y: crop[1], width: crop[2], height: crop[3]))!
            }
            let box = cell["box"] as! [Double]
            try require(box.count == 4 && box[0] >= 0 && box[1] >= 0 && box[2] > 0 && box[3] > 0 && box[0] + box[2] <= Double(width) && box[1] + box[3] <= Double(height), "Cell outside canvas")
            let scale = min(1, min(box[2] / Double(image.width), box[3] / Double(image.height)))
            let w = Double(image.width) * scale, h = Double(image.height) * scale
            cg.draw(image, in: CGRect(x: box[0], y: Double(height) - box[1] - h, width: w, height: h))
            if let label = cell["label"] as? String {
                (label as NSString).draw(at: NSPoint(x: box[0], y: Double(height) - box[1] + 2), withAttributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.black])
            }
        }
        try canvas.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
    } else {
        throw NSError(domain: "Unknown operation", code: 1)
    }
}

do { try run() } catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
