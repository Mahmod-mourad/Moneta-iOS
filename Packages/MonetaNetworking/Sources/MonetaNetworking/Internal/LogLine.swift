import Foundation

/// The facts about one request that are safe to write to a log.
///
/// It is built from an allow list: method, path, request id, attempt, time and result. Headers,
/// bodies, query strings and tokens are never read, so they cannot end up in a log by accident.
struct LogLine: Equatable, Sendable {
    enum Outcome: Equatable, Sendable {
        case status(Int)
        case failure(kind: String)

        static func failure(of error: any Error) -> Outcome {
            switch error {
            case let apiError as APIError: .failure(kind: apiError.kind)
            case is CancellationError: .failure(kind: "cancelled")
            default: .failure(kind: "other")
            }
        }

        var text: String {
            switch self {
            case let .status(code): String(code)
            case let .failure(kind): "failed(\(kind))"
            }
        }
    }

    let requestID: String
    let method: String
    /// The path only. The query is left out because it can hold what the user typed.
    let path: String
    let attempt: Int
    let durationMilliseconds: Int
    let outcome: Outcome

    var outcomeText: String { outcome.text }

    static func make(request: URLRequest, attempt: Int, outcome: Outcome, elapsed: Duration) -> LogLine {
        LogLine(
            requestID: request.value(forHTTPHeaderField: "X-Request-ID") ?? "-",
            method: request.httpMethod ?? "-",
            path: request.url?.path(percentEncoded: true) ?? "-",
            attempt: attempt,
            durationMilliseconds: Int((elapsed / .milliseconds(1)).rounded(.toNearestOrAwayFromZero)),
            outcome: outcome
        )
    }
}
