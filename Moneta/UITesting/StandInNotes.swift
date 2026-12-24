#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// Notes, tags and categories in UI tests, with versions like the mock API.
    final class StandInNotes: StandInPart {
        private struct State {
            var entries: [String: [String: any Sendable]] = [:]
            var conflictedAt: Date?
            var changedAgain = false
        }

        /// `-standInConflict`: another device writes a note just before the first edit arrives.
        private let conflicts: Bool
        /// `-standInConflictAgain`: and once more, for a sync at least three seconds later.
        private let conflictsAgain: Bool
        /// `-standInRefusesNotes`: no edit is ever accepted.
        private let refuses: Bool
        /// `-standInNotesDown`: the notes cannot be reached, and everything else can.
        private let isDown: Bool
        private let state = Mutex(State())

        init(arguments: [String]) {
            conflicts = arguments.contains("-standInConflict")
            conflictsAgain = arguments.contains("-standInConflictAgain")
            refuses = arguments.contains("-standInRefusesNotes")
            isDown = arguments.contains("-standInNotesDown")
        }

        func handles(_ path: String) -> Bool { path == "/changes" || path.hasPrefix("/transactions/") }

        func respond(to request: URLRequest) throws -> HTTPResponse {
            if isDown { throw URLError(.cannotConnectToHost) }
            return try state.withLock { state in
                guard let id = request.url?.lastPathComponent, request.httpMethod == "PATCH" else {
                    if conflictsAgain { Self.changeAgain(&state) }
                    return try Self.json(200, [
                        "items": Array(state.entries.values), "cursor": "all", "hasMore": false
                    ])
                }
                if refuses { return HTTPResponse(status: 400) }
                if conflicts, state.conflictedAt == nil {
                    state.conflictedAt = Date()
                    state.entries[id] = Self.entry(id, note: "Team lunch, paid by Sam", version: 1)
                }
                var entry = state.entries[id] ?? Self.entry(id, note: "", version: 0)
                let version = entry["version"] as? Int ?? 0
                guard request.value(forHTTPHeaderField: "If-Match") == "\"\(version)\"" else {
                    return HTTPResponse(status: 409)
                }
                let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
                if let note = body["note"] as? String { entry["note"] = note }
                if let tags = body["tags"] as? [String] { entry["tags"] = tags }
                if let category = body["category"] { entry["category"] = category as? String ?? NSNull() }
                entry["version"] = version + 1
                state.entries[id] = entry
                return try Self.json(200, entry)
            }
        }

        private static func changeAgain(_ state: inout State) {
            guard !state.changedAgain, let first = state.conflictedAt, Date().timeIntervalSince(first) > 3
            else { return }
            state.changedAgain = true
            for id in state.entries.keys { state.entries[id] = entry(id, note: "Team dinner, paid by Kim", version: 2) }
        }

        private static func entry(_ id: String, note: String, version: Int) -> [String: any Sendable] {
            ["transactionId": id, "note": note, "tags": [String](), "category": NSNull(), "version": version]
        }

        private static func json(_ status: Int, _ object: [String: Any]) throws -> HTTPResponse {
            HTTPResponse(status: status, data: try JSONSerialization.data(withJSONObject: object))
        }
    }
#endif
