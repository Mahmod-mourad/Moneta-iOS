import Foundation
import MonetaNetworking
import Synchronization
@testable import Transactions

/// The server's side of notes, tags and categories: versions, conflicts and a list of changes, like the mock API.
final class FakeNotes: Sendable {
    struct Entry {
        var note = "", tags: [String] = [], category: String?, version = 0, sequence = 0
        /// The ids of the edits that were saved.
        var applied: Set<String> = []
    }

    private struct State {
        var entries: [String: Entry] = [:]
        var sequence = 0
        var epoch = "one"
        var losesNextAnswer = false
        var refusesWith: Int?
        var edits = 0
        /// Nil never fails.
        var changeRequestsLeft: Int?
    }

    private let state = Mutex(State())

    /// How many edits were saved. A lost answer still counts: the server has it.
    var edits: Int { state.withLock { $0.edits } }
    func entry(_ id: String) -> Entry? { state.withLock { $0.entries[id] } }

    /// Someone changes it on another phone.
    func change(_ id: String, _ change: (inout Entry) -> Void) {
        state.withLock { state in
            var entry = state.entries[id] ?? Entry()
            change(&entry)
            Self.store(entry, id, in: &state)
        }
    }

    func loseNextAnswer() { state.withLock { $0.losesNextAnswer = true } }
    func refuse(with status: Int?) { state.withLock { $0.refusesWith = status } }

    func failAfterChangeRequests(_ count: Int?) { state.withLock { $0.changeRequestsLeft = count } }

    /// The mock keeps everything in memory.
    func restart() { state.withLock { $0 = State(epoch: "two") } }

    private static func store(_ entry: Entry, _ id: String, in state: inout State) {
        state.sequence += 1
        var entry = entry
        (entry.version, entry.sequence) = (entry.version + 1, state.sequence)
        state.entries[id] = entry
    }

    func answer(_ request: URLRequest, _ url: URL) throws -> HTTPResponse {
        try state.withLock { state in
            guard url.path == "/changes" else { return try Self.edit(request, url.lastPathComponent, &state) }
            if let left = state.changeRequestsLeft {
                guard left > 0 else { throw URLError(.networkConnectionLost) }
                state.changeRequestsLeft = left - 1
            }
            return Self.changes(url, state)
        }
    }

    /// Two at a time, so that reading more than one page is tested too.
    private static func changes(_ url: URL, _ state: State) -> HTTPResponse {
        let since = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value
        let parts = since?.split(separator: ".") ?? []
        if let epoch = parts.first, epoch != state.epoch { return HTTPResponse(status: 410) }
        let start = parts.last.flatMap { Int($0) } ?? 0
        let newer = state.entries.filter { $0.value.sequence > start }.sorted { $0.value.sequence < $1.value.sequence }
        let page = newer.prefix(2)
        return json(200, [
            "items": page.map { body($0.key, $0.value) }, "hasMore": newer.count > page.count,
            "cursor": "\(state.epoch).\(page.last?.value.sequence ?? start)"
        ])
    }

    private static func edit(_ request: URLRequest, _ id: String, _ state: inout State) throws -> HTTPResponse {
        if let status = state.refusesWith { return HTTPResponse(status: status) }
        var entry = state.entries[id] ?? Entry()
        let key = request.value(forHTTPHeaderField: "Idempotency-Key") ?? ""
        if entry.applied.contains(key) { return json(200, body(id, entry)) }
        guard request.value(forHTTPHeaderField: "If-Match") == "\"\(entry.version)\"" else {
            return json(409, ["error": ["code": "version_conflict", "message": "", "requestId": ""]])
        }
        let object = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
        if let note = object["note"] as? String { entry.note = note }
        if let tags = object["tags"] as? [String] { entry.tags = tags }
        if let category = object["category"] { entry.category = category as? String }
        entry.applied.insert(key)
        store(entry, id, in: &state)
        state.edits += 1
        if state.losesNextAnswer {
            state.losesNextAnswer = false
            throw URLError(.networkConnectionLost)
        }
        return json(200, body(id, state.entries[id] ?? entry))
    }

    private static func body(_ id: String, _ entry: Entry) -> [String: Any] {
        [
            "transactionId": id, "note": entry.note, "tags": entry.tags,
            "category": entry.category ?? NSNull(), "version": entry.version
        ]
    }

    private static func json(_ status: Int, _ object: [String: Any]) -> HTTPResponse {
        HTTPResponse(status: status, data: (try? JSONSerialization.data(withJSONObject: object)) ?? Data())
    }
}

/// Lays fixed notes over rows, for tests of the screens' models.
final class FakeAnnotations: AnnotationsRepository {
    struct State {
        var annotations: [String: Annotation] = [:]
        var problem: AnnotationProblem?
        var choices: [AnnotationChoice] = []
        var isBroken = false
        /// The other version changed since the problem was read.
        var isOutdated = false
    }

    struct Broken: Error {}
    let state = Mutex(State())

    func set(_ annotation: Annotation, for id: String) { state.withLock { $0.annotations[id] = annotation } }

    func annotated(_ rows: [Transaction]) async -> [Transaction] {
        rows.map { row in
            var row = row
            row.annotation = state.withLock { $0.annotations[row.id] } ?? Annotation()
            return row
        }
    }

    func current(for transactionID: String) async throws -> Annotation {
        state.withLock { $0.annotations[transactionID] } ?? Annotation()
    }

    func save(_ edit: AnnotationEdit, for transactionID: String) async throws {
        if state.withLock({ $0.isBroken }) { throw Broken() }
        set(edit.applied(to: try await current(for: transactionID)), for: transactionID)
    }

    func problem(for transactionID: String) async throws -> AnnotationProblem? { state.withLock { $0.problem } }

    func resolve(
        _ problem: AnnotationProblem, for transactionID: String, keeping choice: AnnotationChoice
    ) async throws -> Bool {
        state.withLock { state in
            guard !state.isOutdated else { return false }
            (state.problem, state.choices) = (nil, state.choices + [choice])
            return true
        }
    }
}
