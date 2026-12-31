import Foundation

/// Sends the request again after a failure the ``RetryPolicy`` allows. It is the outermost link,
/// so every retry goes through the whole chain below it again.
struct RetryHandler: RequestHandler {
    let next: any RequestHandler
    let policy: RetryPolicy
    let sleep: @Sendable (Duration) async throws -> Void
    let random: @Sendable () -> Double

    /// What one attempt came to.
    private enum Attempt {
        /// Keep this answer. It worked, or retrying would not change it.
        case done(HTTPResponse)
        /// Keep this error. Retrying would not change it, or it is a cancellation.
        case fatal(any Error)
        /// A failure the policy may retry. `last` is what to hand back if it decides to stop.
        case failed(RetryPolicy.Failure, last: Result<HTTPResponse, any Error>)
    }

    func handle(_ request: URLRequest, context: RequestContext) async throws -> HTTPResponse {
        // Pieces that were handed out cannot be taken back, so such an answer is not started again.
        guard context.method.isIdempotent, context.onPiece == nil, policy.maxAttempts > 1 else {
            return try await next.handle(request, context: context)
        }
        var number = 1
        var timeouts = 0
        while true {
            try Task.checkCancellation()
            var current = context
            current.attempt = number
            switch await attempt(request, current) {
            case let .done(response):
                return response
            case let .fatal(error):
                throw error
            case let .failed(failure, last):
                if failure == .timeout { timeouts += 1 }
                let decision = policy.decision(after: failure, attempt: number, timeouts: timeouts, jitter: random())
                guard case let .retry(wait) = decision else { return try last.get() }
                try await sleep(wait)
                number += 1
            }
        }
    }

    private func attempt(_ request: URLRequest, _ context: RequestContext) async -> Attempt {
        do {
            let response = try await next.handle(request, context: context)
            guard let failure = RetryPolicy.Failure(response) else { return .done(response) }
            return .failed(failure, last: .success(response))
        } catch {
            guard let failure = RetryPolicy.Failure(error) else { return .fatal(error) }
            return .failed(failure, last: .failure(error))
        }
    }
}
