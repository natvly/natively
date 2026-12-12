import Foundation

func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw NSError(domain: "Evidence", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
}
func xml(_ path: String) throws -> XMLDocument { try XMLDocument(contentsOf: URL(fileURLWithPath: path)) }
func nodes(_ node: XMLNode, _ xpath: String) throws -> [XMLNode] { try node.nodes(forXPath: xpath) }
func attribute(_ node: XMLNode, _ name: String) -> String? { (node as? XMLElement)?.attribute(forName: name)?.stringValue }
func json(_ path: String) throws -> [String: Any] { try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as! [String: Any] }
func marker(_ text: String, _ name: String) throws -> Double {
    let regex = try NSRegularExpression(pattern: "RANGE_\(name) time=([0-9.]+)")
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let range = Range(match.range(at: 1), in: text), let value = Double(text[range]) else { throw NSError(domain: "Missing \(name)", code: 1) }
    return value
}

do {
    try require(CommandLine.arguments.count == 3, "Usage: swift tool/evidence/trace.swift CAPTURE_DIR OUTPUT.json")
    let root = CommandLine.arguments[1]
    let toc = try xml("\(root)/toc.xml")
    let date = try nodes(toc, "//start-date").first?.stringValue ?? ""
    let parser = ISO8601DateFormatter()
    parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    var parsed = parser.date(from: date)
    if parsed == nil { parser.formatOptions = [.withInternetDateTime]; parsed = parser.date(from: date) }
    try require(parsed != nil, "Missing capture date")
    let epoch = parsed!.timeIntervalSince1970
    let log = try String(contentsOfFile: "\(root)/test.log", encoding: .utf8)
    let begin = try marker(log, "BEGIN"), end = try marker(log, "END")
    let pid = try json("\(root)/attach.json")["pid"] as! NSNumber
    func read(_ schema: String) throws -> [[String: String]] {
        let doc = try xml("\(root)/\(schema).xml")
        var ids: [String: XMLNode] = [:]
        for node in try nodes(doc, "//*[@id]") { ids[attribute(node, "id")!] = node }
        let columns = try nodes(doc, "//schema/col/mnemonic").map { $0.stringValue! }
        try require(!columns.isEmpty, "Missing schema \(schema)")
        var output: [[String: String]] = []
        for row in try nodes(doc, "//row") {
            let cells = (row.children ?? []).filter { $0.kind == .element }
            try require(cells.count == columns.count, "Malformed trace row")
            var values: [String: String] = [:], formats: [String: String] = [:]
            for (key, cell) in zip(columns, cells) {
                var node = cell, seen = Set<String>()
                while let ref = attribute(node, "ref") {
                    try require(seen.insert(ref).inserted && ids[ref] != nil, "Broken/cyclic trace reference \(ref)")
                    node = ids[ref]!
                }
                values[key] = node.stringValue?.isEmpty == false ? node.stringValue! : attribute(node, "fmt") ?? ""
                formats[key] = attribute(node, "fmt") ?? ""
            }
            guard let start = Double(values["start"] ?? "") else { throw NSError(domain: "Missing start", code: 1) }
            if start / 1e9 + epoch < begin || start / 1e9 + epoch > end { continue }
            if values["process"] != nil && !(formats["process"] ?? "").hasSuffix("(\(pid))") { continue }
            output.append(values)
        }
        return output
    }
    let schemas = ["hitches", "hitches-updates", "hitches-renders", "hitches-framewait", "hitches-gpu", "hitches-frame-lifetimes"]
    var all: [String: [[String: String]]] = [:]
    for schema in schemas { all[schema] = try read(schema) }
    let swaps = Set(all["hitches-updates"]!.compactMap { $0["swap-id"] })
    var tables: [String: Any] = [:]
    for schema in schemas {
        let rows = all[schema]!.filter { schema == "hitches" || schema == "hitches-updates" || swaps.contains($0["swap-id"] ?? "") }
        let durations = try rows.map { row -> Double in
            guard let duration = Double(row["duration"] ?? "") else { throw NSError(domain: "Invalid duration", code: 1) }
            return duration / 1e6
        }.sorted()
        tables[schema] = ["count": durations.count, "max_ms": durations.last ?? 0, "p95_ms": durations.isEmpty ? 0 : durations[Int(Double(durations.count - 1) * 0.95)], "over_8_333_ms": durations.filter { $0 > 8.333333 }.count]
    }
    let hitches: [[String: Any]] = all["hitches"]!.map { row in
        var result: [String: Any] = row
        var phases: [String: [Double]] = [:]
        for schema in ["hitches-updates", "hitches-renders", "hitches-gpu"] {
            phases[schema] = all[schema]!.filter { $0["swap-id"] == row["swap-id"] }.map { (Double($0["duration"]!)! / 1e6 * 1e6).rounded() / 1e6 }
        }
        result["associated_phases_ms"] = phases
        return result
    }
    let lines = try String(contentsOfFile: "\(root)/display-probe.csv", encoding: .utf8).split(separator: "\n").map(String.init)
    let pans = lines.filter { $0.hasPrefix("PAN,") }, csv = lines.filter { !$0.hasPrefix("PAN,") }
    try require(csv.count > 1, "Missing telemetry")
    let columns = csv[0].components(separatedBy: ",")
    let rows = csv.dropFirst().map { Dictionary(uniqueKeysWithValues: zip(columns, $0.components(separatedBy: ","))) }
    let active = rows.filter { Double($0["epoch"]!)! >= begin && Double($0["epoch"]!)! <= end }
    let result: [String: Any] = ["pid": pid, "capture_start": epoch, "workload_start": begin, "workload_end": end, "tables": tables, "hitches": hitches, "telemetry": ["pans": pans.count, "decelerating_pan_starts": pans.filter { $0.contains("=true") }.count, "first_offset": active.first?["offset"] as Any? ?? NSNull(), "last_offset": active.last?["offset"] as Any? ?? NSNull(), "last_inset": active.last?["inset"] as Any? ?? NSNull(), "last_epoch": Double(rows.last!["epoch"]!)!]]
    try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
} catch { fputs("\(error)\n", stderr); exit(1) }
