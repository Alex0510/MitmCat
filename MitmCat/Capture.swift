import Foundation

struct Capture: Codable {
    let id: Int64
    let time: String
    let method: String
    let scheme: String
    let host: String
    let path: String
    let status: Int
    let durationMs: Int64
    let reqSize: Int64
    let respSize: Int64
    let reqHeaders: [String: [String]]
    let respHeaders: [String: [String]]
    let reqPreview: String
    let respPreview: String
    let error: String?

    var displayTitle: String {
        "\(method) \(host)\(path)"
    }

    var detailText: String {
        var lines: [String] = []
        lines.append("\(method) \(scheme)://\(host)\(path)")
        lines.append("Status: \(status)")
        lines.append("Time: \(time)")
        lines.append("Duration: \(durationMs) ms")
        lines.append("Request size: \(reqSize) bytes")
        lines.append("Response size: \(respSize) bytes")
        if let error, !error.isEmpty {
            lines.append("Error: \(error)")
        }
        lines.append("")
        lines.append("--- Request headers ---")
        lines.append(Self.formatHeaders(reqHeaders))
        if !reqPreview.isEmpty {
            lines.append("")
            lines.append("--- Request body ---")
            lines.append(reqPreview)
        }
        lines.append("")
        lines.append("--- Response headers ---")
        lines.append(Self.formatHeaders(respHeaders))
        if !respPreview.isEmpty {
            lines.append("")
            lines.append("--- Response body ---")
            lines.append(respPreview)
        }
        return lines.joined(separator: "\n")
    }

    private static func formatHeaders(_ headers: [String: [String]]) -> String {
        headers.keys.sorted().map { key in
            let values = headers[key] ?? []
            return values.map { "\(key): \($0)" }.joined(separator: "\n")
        }.joined(separator: "\n")
    }
}
