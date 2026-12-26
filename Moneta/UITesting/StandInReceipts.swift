#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// What receipts say, in UI tests. Like the mock API it refuses anything that looks like a picture.
    final class StandInReceipts: StandInPart {
        private static let fields: Set<String> = [
            "transactionId", "merchant", "total", "currency", "date", "addedAt"
        ]
        private let entries: Mutex<[String: [String: any Sendable]]>

        /// `-standInReceipts` starts with one that another phone added.
        init(arguments: [String]) {
            let id = "0b9f0c5e-5a53-4c51-9d0a-0f0f5a1c2b3d"
            entries = Mutex(arguments.contains("-standInReceipts") ? [id: [
                "id": id, "transactionId": NSNull(), "merchant": "Station Bakery", "total": "4.80",
                "currency": "EUR", "date": "2026-12-20", "addedAt": "2026-12-20T09:00:00Z"
            ]] : [:])
        }

        func handles(_ path: String) -> Bool { path.hasPrefix("/receipts") }

        func respond(to request: URLRequest) throws -> HTTPResponse {
            try entries.withLock { entries in
                guard let id = request.url?.lastPathComponent, request.httpMethod != "GET" else {
                    return try Self.json(["items": Array(entries.values)])
                }
                if request.httpMethod == "DELETE" {
                    entries[id] = nil
                    return HTTPResponse(status: 204)
                }
                let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
                guard Set(body.keys) == Self.fields else { return HTTPResponse(status: 400) }
                var entry: [String: any Sendable] = ["id": id]
                for (key, value) in body { entry[key] = value as? String ?? NSNull() }
                entries[id] = entry
                return try Self.json(entry)
            }
        }

        private static func json(_ object: [String: Any]) throws -> HTTPResponse {
            HTTPResponse(status: 200, data: try JSONSerialization.data(withJSONObject: object))
        }
    }
#endif
