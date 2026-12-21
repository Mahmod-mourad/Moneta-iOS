import Foundation

extension RetryPolicy {
    /// What went wrong with an attempt, in the terms the policy cares about.
    enum Failure: Equatable, Sendable {
        /// The server answered with a status that may pass (5xx or 429). `retryAfter` is its hint.
        case responded(retryAfter: Duration?)
        case offline
        case timeout

        /// `nil` means this answer is not a failure to retry: keep it.
        init?(_ response: HTTPResponse) {
            switch response.status {
            case 429, 500, 502, 503, 504:
                self = .responded(retryAfter: ResponseValidator.retryAfter(in: response))
            default:
                return nil
            }
        }

        /// `nil` means this error must not be retried: cancellation, TLS problems, bad data.
        init?(_ error: any Error) {
            switch TransportErrors.normalize(error) as? APIError {
            case .offline: self = .offline
            case .timeout: self = .timeout
            default: return nil
            }
        }
    }

    enum Decision: Equatable, Sendable {
        case stop
        case retry(after: Duration)
    }

    /// The wait after attempt number `attempt` (1 for the first try). It doubles each time up to
    /// ``maxDelay``, then the jitter takes between 0 % and 50 % off, so many clients that failed
    /// together do not all come back at the same moment. `jitter` is a random number from 0 to 1.
    func delay(afterAttempt attempt: Int, jitter: Double) -> Duration {
        let doublings = Double(min(max(attempt - 1, 0), 30))
        let grown = min(baseDelay * pow(2, doublings), maxDelay)
        return grown * (0.5 + 0.5 * min(max(jitter, 0), 1))
    }

    /// - Parameters:
    ///   - attempt: The number of the attempt that just failed, starting at 1.
    ///   - timeouts: How many attempts timed out so far, this one included.
    func decision(after failure: Failure, attempt: Int, timeouts: Int, jitter: Double) -> Decision {
        guard attempt < maxAttempts else { return .stop }
        let backoff = Decision.retry(after: delay(afterAttempt: attempt, jitter: jitter))
        switch failure {
        case .offline:
            return backoff
        case .timeout:
            return timeouts <= timeoutRetries ? backoff : .stop
        case let .responded(hint?):
            return hint <= maxDelay ? .retry(after: hint) : .stop
        case .responded(nil):
            return backoff
        }
    }
}
