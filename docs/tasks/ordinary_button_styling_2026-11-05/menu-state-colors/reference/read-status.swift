import Foundation
import Vision

// Evidence only: independently read visible application/reference status labels.
for path in CommandLine.arguments.dropFirst() {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    try VNImageRequestHandler(url: URL(fileURLWithPath: path)).perform([request])
    let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    let status = lines.filter { $0.contains("Selections") || $0.contains("styled") || $0.contains("enabled") }
    let record: [String: Any] = ["path": path, "status": status]
    let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
    print(String(decoding: data, as: UTF8.self))
}
