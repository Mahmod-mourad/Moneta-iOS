import Core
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

/// The server's side of receipts, like the mock API: the last change wins and a deleted one stays deleted.
final class FakeReceiptServer: HTTPTransport {
    private struct State {
        var entries: [String: [String: any Sendable]] = [:]
        var removed: Set<String> = []
        var bodies: [Data] = []
        var failure: URLError.Code?
        var refusesWith: Int?
        var refusesDeletionsWith: Int?
        var losesNextAnswer = false
    }

    private let state = Mutex(State())
    private let held = Mutex<HeldAnswer?>(nil)

    /// The next list is read now and arrives only when it is released, as on a slow network.
    func holdNextList() -> HeldAnswer {
        let answer = HeldAnswer()
        held.withLock { $0 = answer }
        return answer
    }

    var ids: [String] { state.withLock { $0.entries.keys.sorted() } }
    var bodies: [Data] { state.withLock { $0.bodies } }
    func value(_ id: UUID, _ field: String) -> String? {
        state.withLock { $0.entries[id.uuidString.lowercased()]?[field] as? String }
    }

    func fail(_ code: URLError.Code?) { state.withLock { $0.failure = code } }
    func refuse(with status: Int?) { state.withLock { $0.refusesWith = status } }
    func refuseDeletions(with status: Int?) { state.withLock { $0.refusesDeletionsWith = status } }
    func loseNextAnswer() { state.withLock { $0.losesNextAnswer = true } }
    func removeElsewhere(_ id: UUID) {
        state.withLock {
            $0.entries[id.uuidString.lowercased()] = nil
            $0.removed.insert(id.uuidString.lowercased())
        }
    }

    func addElsewhere(_ id: UUID, _ changes: [String: any Sendable] = [:]) {
        let entry: [String: any Sendable] = [
            "id": id.uuidString.lowercased(), "transactionId": NSNull(), "merchant": "Bakery", "total": "4.80",
            "currency": "EUR", "date": "2026-12-20", "addedAt": "2026-12-20T09:00:00Z"
        ]
        state.withLock { $0.entries[id.uuidString.lowercased()] = entry.merging(changes) { $1 } }
    }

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
        try state.withLock { state in
            if let failure = state.failure { throw URLError(failure) }
            let id = request.url?.lastPathComponent ?? ""
            switch request.httpMethod {
            case "GET": return try Self.json(["items": Array(state.entries.values)])
            case "DELETE":
                if let status = state.refusesDeletionsWith { return HTTPResponse(status: status) }
                state.entries[id] = nil
                state.removed.insert(id)
                return HTTPResponse(status: 204)
            default:
                if let status = state.refusesWith { return HTTPResponse(status: status) }
                if state.removed.contains(id) { return HTTPResponse(status: 410) }
                let body = request.httpBody ?? Data()
                state.bodies.append(body)
                var entry: [String: any Sendable] = ["id": id]
                for (key, value) in try JSONSerialization.jsonObject(with: body) as? [String: Any] ?? [:] {
                    entry[key] = value as? String ?? NSNull()
                }
                state.entries[id] = entry
                if state.losesNextAnswer {
                    state.losesNextAnswer = false
                    throw URLError(.networkConnectionLost)
                }
                return try Self.json(entry)
            }
        }
    }

    private static func json(_ object: [String: Any]) throws -> HTTPResponse {
        HTTPResponse(status: 200, data: try JSONSerialization.data(withJSONObject: object))
    }
}
