import Foundation

/// Export format for capture history.
enum CaptureExportFormat {
    case har
    case json

    var fileExtension: String {
        switch self {
        case .har: return "har"
        case .json: return "json"
        }
    }
}

/// A history export payload: either capture sessions or favorite requests.
/// Pure Foundation (no UIKit) so the encoding logic stays testable.
struct CaptureExportDocument {
    /// Machine-readable scope identifier written into the JSON export,
    /// e.g. "allSessions", "session", "favorites", "favorite".
    let scope: String
    let sessions: [CaptureSession]
    let favorites: [FavoriteCapture]

    static func sessions(_ sessions: [CaptureSession], scope: String) -> CaptureExportDocument {
        CaptureExportDocument(scope: scope, sessions: sessions, favorites: [])
    }

    static func favorites(_ favorites: [FavoriteCapture], scope: String) -> CaptureExportDocument {
        CaptureExportDocument(scope: scope, sessions: [], favorites: favorites)
    }

    /// All captures in chronological order (oldest first), as HAR expects.
    var capturesChronological: [Capture] {
        let all = sessions.flatMap(\.captures) + favorites.map(\.capture)
        return all.sorted { lhs, rhs in
            let leftDate = lhs.parsedDate ?? .distantPast
            let rightDate = rhs.parsedDate ?? .distantPast
            if leftDate != rightDate { return leftDate < rightDate }
            return lhs.id < rhs.id
        }
    }

    var captureCount: Int {
        sessions.reduce(0) { $0 + $1.captures.count } + favorites.count
    }
}

enum CaptureExporter {
    /// Version string written into HAR `log.creator.version`.
    static let creatorVersion = "1.1"

    static func data(
        for document: CaptureExportDocument,
        format: CaptureExportFormat,
        exportedAt: Date = Date()
    ) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        switch format {
        case .har:
            return try encoder.encode(HARLog(document: document))
        case .json:
            return try encoder.encode(JSONExport(document: document, exportedAt: exportedAt))
        }
    }

    /// e.g. "MitmCat-全部会话-20261225-143005.har"
    static func fileName(
        scopeLabel: String,
        format: CaptureExportFormat,
        date: Date = Date()
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let safeLabel = scopeLabel
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>"))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let label = safeLabel.isEmpty ? "History" : safeLabel
        return "MitmCat-\(label)-\(formatter.string(from: date)).\(format.fileExtension)"
    }

    /// Writes the export to a temporary file and returns its URL,
    /// ready to hand to UIActivityViewController.
    static func writeTemporaryFile(
        for document: CaptureExportDocument,
        format: CaptureExportFormat,
        scopeLabel: String,
        exportedAt: Date = Date()
    ) throws -> URL {
        let data = try data(for: document, format: format, exportedAt: exportedAt)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MitmCatExports", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(
            fileName(scopeLabel: scopeLabel, format: format, date: exportedAt)
        )
        try data.write(to: url, options: [.atomic])
        return url
    }

    // MARK: - Shared helpers

    fileprivate static func iso8601String(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    fileprivate static func mimeType(from contentType: String?) -> String {
        guard let contentType, !contentType.isEmpty else { return "application/octet-stream" }
        let mime = contentType.split(separator: ";").first.map {
            $0.trimmingCharacters(in: .whitespaces)
        } ?? contentType
        return mime.isEmpty ? "application/octet-stream" : mime
    }
}

// MARK: - JSON export

/// JSON export envelope. Capture records keep every stored field verbatim;
/// body fields are the previews MitmCat captured (possibly truncated, or a
/// "[binary …]" placeholder) — they are exported as-is, never reconstructed.
private struct JSONExport: Encodable {
    let exportedAt: String
    let scope: String
    let count: Int
    let sessions: [SessionRecord]
    let favorites: [FavoriteRecord]

    init(document: CaptureExportDocument, exportedAt: Date) {
        self.exportedAt = CaptureExporter.iso8601String(from: exportedAt)
        self.scope = document.scope
        self.count = document.captureCount
        self.sessions = document.sessions.map(SessionRecord.init)
        self.favorites = document.favorites.map(FavoriteRecord.init)
    }

    struct SessionRecord: Encodable {
        let id: String
        let startedAt: String
        let endedAt: String?
        let requestCount: Int
        let errorCount: Int
        let totalBytes: Int64
        let captures: [CaptureRecord]

        init(session: CaptureSession) {
            self.id = session.id.uuidString
            self.startedAt = CaptureExporter.iso8601String(from: session.startedAt)
            self.endedAt = session.endedAt.map(CaptureExporter.iso8601String)
            self.requestCount = session.requestCount
            self.errorCount = session.errorCount
            self.totalBytes = session.totalBytes
            self.captures = session.captures.map(CaptureRecord.init)
        }

        private enum CodingKeys: String, CodingKey {
            case id, startedAt, endedAt, requestCount, errorCount, totalBytes, captures
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(startedAt, forKey: .startedAt)
            // Keep the key present (null while the session is still active).
            try container.encode(endedAt, forKey: .endedAt)
            try container.encode(requestCount, forKey: .requestCount)
            try container.encode(errorCount, forKey: .errorCount)
            try container.encode(totalBytes, forKey: .totalBytes)
            try container.encode(captures, forKey: .captures)
        }
    }

    struct FavoriteRecord: Encodable {
        let id: String
        let savedAt: String
        let capture: CaptureRecord

        init(favorite: FavoriteCapture) {
            self.id = favorite.id
            self.savedAt = CaptureExporter.iso8601String(from: favorite.savedAt)
            self.capture = CaptureRecord(capture: favorite.capture)
        }
    }

    struct CaptureRecord: Encodable {
        let id: Int64
        let time: String
        let method: String
        let scheme: String
        let host: String
        let path: String
        let url: String
        let status: Int
        let durationMs: Int64
        let reqSize: Int64
        let respSize: Int64
        let reqHeaders: [String: [String]]
        let respHeaders: [String: [String]]
        let reqPreview: String
        let respPreview: String
        let error: String?

        init(capture: Capture) {
            self.id = capture.id
            self.time = capture.time
            self.method = capture.method
            self.scheme = capture.scheme
            self.host = capture.host
            self.path = capture.path
            self.url = capture.fullURL
            self.status = capture.status
            self.durationMs = capture.durationMs
            self.reqSize = capture.reqSize
            self.respSize = capture.respSize
            self.reqHeaders = capture.reqHeaders
            self.respHeaders = capture.respHeaders
            self.reqPreview = capture.reqPreview
            self.respPreview = capture.respPreview
            self.error = capture.error
        }

        private enum CodingKeys: String, CodingKey {
            case id, time, method, scheme, host, path, url, status, durationMs
            case reqSize, respSize, reqHeaders, respHeaders, reqPreview, respPreview, error
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(time, forKey: .time)
            try container.encode(method, forKey: .method)
            try container.encode(scheme, forKey: .scheme)
            try container.encode(host, forKey: .host)
            try container.encode(path, forKey: .path)
            try container.encode(url, forKey: .url)
            try container.encode(status, forKey: .status)
            try container.encode(durationMs, forKey: .durationMs)
            try container.encode(reqSize, forKey: .reqSize)
            try container.encode(respSize, forKey: .respSize)
            try container.encode(reqHeaders, forKey: .reqHeaders)
            try container.encode(respHeaders, forKey: .respHeaders)
            try container.encode(reqPreview, forKey: .reqPreview)
            try container.encode(respPreview, forKey: .respPreview)
            // Keep the key present (null when the request succeeded).
            try container.encode(error, forKey: .error)
        }
    }
}

// MARK: - HAR 1.2 export

private struct HARLog: Encodable {
    let log: Log

    init(document: CaptureExportDocument) {
        self.log = Log(entries: document.capturesChronological.map(HAREntry.init))
    }

    struct Log: Encodable {
        let version = "1.2"
        let creator = Creator()
        let entries: [HAREntry]
    }

    struct Creator: Encodable {
        let name = "MitmCat"
        let version = CaptureExporter.creatorVersion
    }
}

private struct HAREntry: Encodable {
    let startedDateTime: String
    /// Total elapsed time in milliseconds.
    let time: Double
    let request: Request
    let response: Response
    let cache = Cache()
    let timings: Timings
    /// Non-standard HAR extension fields (underscore-prefixed per spec).
    let captureId: Int64
    let error: String?

    init(capture: Capture) {
        if let date = capture.parsedDate {
            self.startedDateTime = CaptureExporter.iso8601String(from: date)
        } else {
            self.startedDateTime = capture.time
        }
        self.time = Double(capture.durationMs)
        self.request = Request(capture: capture)
        self.response = Response(capture: capture)
        // MitmCat only records the total duration; attribute it to `wait`
        // rather than inventing send/receive splits.
        self.timings = Timings(send: 0, wait: Double(capture.durationMs), receive: 0)
        self.captureId = capture.id
        self.error = (capture.error?.isEmpty ?? true) ? nil : capture.error
    }

    private enum CodingKeys: String, CodingKey {
        case startedDateTime, time, request, response, cache, timings
        case captureId = "_captureId"
        case error = "_error"
    }

    struct Cache: Encodable {}

    struct Timings: Encodable {
        let send: Double
        let wait: Double
        let receive: Double
    }

    struct NameValue: Encodable {
        let name: String
        let value: String
    }

    struct Request: Encodable {
        let method: String
        let url: String
        /// MitmCat does not record the negotiated HTTP version; the proxy
        /// speaks HTTP/1.1 to clients, so that is what is reported.
        let httpVersion = "HTTP/1.1"
        let cookies: [NameValue] = []
        let headers: [NameValue]
        let queryString: [NameValue]
        let headersSize = -1
        let bodySize: Int64
        let postData: PostData?

        init(capture: Capture) {
            self.method = capture.method
            self.url = capture.fullURL
            self.headers = capture.sortedReqHeaders.map { NameValue(name: $0.key, value: $0.value) }
            let components = URLComponents(string: capture.fullURL)
            self.queryString = (components?.queryItems ?? []).map {
                NameValue(name: $0.name, value: $0.value ?? "")
            }
            self.bodySize = capture.reqSize
            if capture.reqPreview.isEmpty {
                self.postData = nil
            } else {
                self.postData = PostData(
                    mimeType: CaptureExporter.mimeType(from: capture.requestContentType),
                    text: capture.reqPreview
                )
            }
        }

        struct PostData: Encodable {
            let mimeType: String
            /// Request body preview as captured (may be truncated, or a
            /// "[binary …]" placeholder for binary payloads).
            let text: String
        }
    }

    struct Response: Encodable {
        let status: Int
        let statusText: String
        let httpVersion = "HTTP/1.1"
        let cookies: [NameValue] = []
        let headers: [NameValue]
        let content: Content
        let redirectURL = ""
        let headersSize = -1
        let bodySize: Int64

        init(capture: Capture) {
            self.status = capture.status
            if capture.status > 0 {
                self.statusText = HTTPURLResponse.localizedString(forStatusCode: capture.status)
            } else {
                self.statusText = capture.error ?? ""
            }
            self.headers = capture.sortedRespHeaders.map { NameValue(name: $0.key, value: $0.value) }
            self.content = Content(
                size: capture.respSize,
                mimeType: CaptureExporter.mimeType(from: capture.responseContentType),
                text: capture.respPreview.isEmpty ? nil : capture.respPreview
            )
            self.bodySize = capture.respSize
        }

        struct Content: Encodable {
            let size: Int64
            let mimeType: String
            /// Response body preview as captured (may be truncated, or a
            /// "[binary …]" placeholder); omitted when nothing was captured.
            let text: String?
        }
    }
}
