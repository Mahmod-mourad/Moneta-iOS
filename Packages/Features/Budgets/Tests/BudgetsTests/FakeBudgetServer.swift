import Foundation
import MonetaNetworking
import Synchronization

/// An answer that was computed and is still on its way.
final class HeldAnswer: Sendable {
    private let reached = AsyncStream.makeStream(of: Void.self)
    private let released = AsyncStream.makeStream(of: Void.self)

    func wait() async {
        reached.continuation.finish()
        for await _ in released.stream {}
    }

    func untilItIsOnItsWay() async { for await _ in reached.stream {} }
    func release() { released.continuation.finish() }
}

/// The server's side of budgets: one per category, versions and conflicts, like the mock API.
final class FakeBudgetServer: HTTPTransport {
    struct Entry { var limit: String?, currency: String?, warnAt: Int?, version = 0, applied: Set<String> = [] }

    private struct State {
        var entries: [String: Entry] = [:]
        var changes = 0
        var puts = 0
        var failure: URLError.Code?
        var losesNextAnswer = false
        var refusesWith: Int?
    }

    private let state = Mutex(State())
    private let held = Mutex<HeldAnswer?>(nil)

    /// The next list is read now and arrives only when it is released, as on a slow network.
    func holdNextList() -> HeldAnswer {
        let answer = HeldAnswer()
        held.withLock { $0 = answer }
        return answer
    }

    /// How many changes were saved. A lost answer still counts: the server has it.
    var changes: Int { state.withLock { $0.changes } }
    /// How often it was asked to save something.
    var puts: Int { state.withLock { $0.puts } }
    func entry(_ category: String) -> Entry? { state.withLock { $0.entries[category] } }
    func fail(_ code: URLError.Code?) { state.withLock { $0.failure = code } }
    func loseNextAnswer() { state.withLock { $0.losesNextAnswer = true } }
    func refuse(with status: Int?) { state.withLock { $0.refusesWith = status } }

    /// Someone changes it on another phone.
    func change(_ category: String, limit: String?, currency: String? = "EUR", warnAt: Int? = 80) {
        state.withLock { state in
            let version = (state.entries[category]?.version ?? 0) + 1
            state.entries[category] = Entry(
                limit: limit, currency: currency, warnAt: warnAt, version: version,
                applied: state.entries[category]?.applied ?? []
            )
        }
    }

    /// The mock keeps everything in memory.
    func restart() { state.withLock { $0 = State() } }

    var client: APIClient {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return APIClient(configuration: configuration, transport: self)
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let response = try answer(request)
        if request.httpMethod == "GET", let answer = held.withLock({ held in
            defer { held = nil }
            return held
        }) { await answer.wait() }
        return response
    }

    private func answer(_ request: URLRequest) throws -> HTTPResponse {
        guard let url = request.url else { throw URLError(.badURL) }
        return try state.withLock { state in
            if let failure = state.failure { throw URLError(failure) }
            guard request.httpMethod == "PUT" else {
                return Self.json(200, ["items": state.entries.map { Self.body($0.key, $0.value) }])
            }
            state.puts += 1
            if let status = state.refusesWith { return HTTPResponse(status: status) }
            let category = url.lastPathComponent
            let version = state.entries[category]?.version ?? 0
            let key = request.value(forHTTPHeaderField: "Idempotency-Key") ?? ""
            if let entry = state.entries[category], entry.applied.contains(key) {
                return Self.json(200, Self.body(category, entry))
            }
            guard request.value(forHTTPHeaderField: "If-Match") == "\"\(version)\"" else {
                return Self.json(409, ["error": ["code": "version_conflict", "message": "", "requestId": ""]])
            }
            let object = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
            let entry = Entry(
                limit: object["limit"] as? String, currency: object["currency"] as? String,
                warnAt: object["warnAt"] as? Int, version: version + 1,
                applied: (state.entries[category]?.applied ?? []).union([key])
            )
            state.entries[category] = entry
            state.changes += 1
            if state.losesNextAnswer {
                state.losesNextAnswer = false
                throw URLError(.networkConnectionLost)
            }
            return Self.json(200, Self.body(category, entry))
        }
    }

    private static func body(_ category: String, _ entry: Entry) -> [String: Any] {
        [
            "category": category, "limit": entry.limit ?? NSNull(), "currency": entry.currency ?? NSNull(),
            "warnAt": entry.warnAt ?? NSNull(), "version": entry.version
        ]
    }

    private static func json(_ status: Int, _ object: [String: Any]) -> HTTPResponse {
        HTTPResponse(status: status, data: (try? JSONSerialization.data(withJSONObject: object)) ?? Data())
    }
}
