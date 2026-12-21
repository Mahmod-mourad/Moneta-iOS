import Foundation
import OSLog

/// Writes one log line for every request that goes out on the wire, including each retry.
struct LoggingHandler: RequestHandler {
    let next: any RequestHandler
    let logger: Logger

    func handle(_ request: URLRequest, context: RequestContext) async throws -> HTTPResponse {
        let clock = ContinuousClock()
        let start = clock.now
        do {
            let response = try await next.handle(request, context: context)
            write(request, context, .status(response.status), clock.now - start)
            return response
        } catch {
            write(request, context, .failure(of: error), clock.now - start)
            throw error
        }
    }

    private func write(
        _ request: URLRequest,
        _ context: RequestContext,
        _ outcome: LogLine.Outcome,
        _ elapsed: Duration
    ) {
        let line = LogLine.make(request: request, attempt: context.attempt, outcome: outcome, elapsed: elapsed)
        let failed = switch outcome {
        case let .status(code): code >= 500
        case .failure: true
        }
        // The path can hold ids, so it is private. Everything else is a fixed word or a number.
        logger.log(
            level: failed ? .error : .info,
            """
            \(line.requestID, privacy: .public) \(line.method, privacy: .public) \(line.path, privacy: .private) \
            \(line.outcomeText, privacy: .public) \(line.durationMilliseconds, privacy: .public)ms \
            try \(line.attempt, privacy: .public)
            """
        )
    }
}
