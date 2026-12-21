import Foundation
@testable import MonetaNetworking
import Testing

struct RetryPolicyTests {
    private let policy = RetryPolicy()

    // MARK: Defaults

    @Test func hasSafeDefaults() {
        #expect(policy.maxAttempts == 3)
        #expect(policy.baseDelay == .milliseconds(300))
        #expect(policy.maxDelay == .seconds(4))
        #expect(policy.timeoutRetries == 1)
        #expect(RetryPolicy.none.maxAttempts == 1)
    }

    // MARK: Delay

    @Test(arguments: [
        // attempt, jitter, expected
        (1, 0.0, Duration.milliseconds(150)),
        (1, 0.5, .milliseconds(225)),
        (1, 1.0, .milliseconds(300)),
        (2, 0.0, .milliseconds(300)),
        (2, 1.0, .milliseconds(600)),
        (3, 0.0, .milliseconds(600)),
        (3, 1.0, .milliseconds(1200)),
        (4, 1.0, .milliseconds(2400)),
        (5, 1.0, .milliseconds(4000)),
        (50, 1.0, .milliseconds(4000)),
        (50, 0.0, .milliseconds(2000))
    ])
    func delayDoublesWithJitterAndIsCapped(attempt: Int, jitter: Double, expected: Duration) {
        #expect(isClose(policy.delay(afterAttempt: attempt, jitter: jitter), expected))
    }

    @Test func jitterOutsideZeroToOneIsClamped() {
        #expect(isClose(policy.delay(afterAttempt: 1, jitter: -3), .milliseconds(150)))
        #expect(isClose(policy.delay(afterAttempt: 1, jitter: 9), .milliseconds(300)))
    }

    @Test func aMaxDelayBelowTheBaseWins() {
        var small = RetryPolicy()
        small.maxDelay = .milliseconds(100)
        #expect(isClose(small.delay(afterAttempt: 1, jitter: 1), .milliseconds(100)))
    }

    // MARK: Decisions

    @Test func retriesAServerFailureWithBackoffUntilTheAttemptsRunOut() {
        let failure = RetryPolicy.Failure.responded(retryAfter: nil)
        #expect(policy
            .decision(after: failure, attempt: 1, timeouts: 0, jitter: 1) == .retry(after: .milliseconds(300)))
        #expect(policy
            .decision(after: failure, attempt: 2, timeouts: 0, jitter: 1) == .retry(after: .milliseconds(600)))
        #expect(policy.decision(after: failure, attempt: 3, timeouts: 0, jitter: 1) == .stop)
    }

    @Test func aPolicyOfOneAttemptNeverRetries() {
        for failure in [RetryPolicy.Failure.offline, .timeout, .responded(retryAfter: nil)] {
            #expect(RetryPolicy.none.decision(after: failure, attempt: 1, timeouts: 1, jitter: 0) == .stop)
        }
    }

    @Test func retriesOfflineLikeAServerFailure() {
        #expect(policy
            .decision(after: .offline, attempt: 1, timeouts: 0, jitter: 0) == .retry(after: .milliseconds(150)))
        #expect(policy.decision(after: .offline, attempt: 3, timeouts: 0, jitter: 0) == .stop)
    }

    @Test func aTimeoutIsRetriedOnlyOnce() {
        var generous = RetryPolicy()
        generous.maxAttempts = 5
        let first = generous.decision(after: .timeout, attempt: 1, timeouts: 1, jitter: 1)
        let second = generous.decision(after: .timeout, attempt: 2, timeouts: 2, jitter: 1)
        #expect(first == .retry(after: .milliseconds(300)))
        #expect(second == .stop)
    }

    @Test func timeoutRetriesCanBeTurnedOff() {
        var strict = RetryPolicy()
        strict.timeoutRetries = 0
        #expect(strict.decision(after: .timeout, attempt: 1, timeouts: 1, jitter: 1) == .stop)
    }

    @Test(arguments: [(0, 0), (1, 1), (2, 2), (30, 30)])
    func theServerHintIsUsedExactlyWithoutJitter(seconds: Int, expected: Int) {
        var long = RetryPolicy()
        long.maxDelay = .seconds(30)
        let decision = long.decision(
            after: .responded(retryAfter: .seconds(seconds)),
            attempt: 1,
            timeouts: 0,
            jitter: 0
        )
        #expect(decision == .retry(after: .seconds(expected)))
    }

    @Test func aHintLongerThanTheMaxDelayMeansDoNotRetry() {
        // Retrying earlier than the server asked would only earn another 429.
        let decision = policy.decision(after: .responded(retryAfter: .seconds(5)), attempt: 1, timeouts: 0, jitter: 0)
        #expect(decision == .stop)
    }

    // MARK: Which answers and errors count as failures

    @Test(arguments: [500, 502, 503, 504])
    func transientStatusesAreFailures(status: Int) {
        #expect(RetryPolicy.Failure(HTTPResponse(status: status)) == .responded(retryAfter: nil))
    }

    @Test(arguments: [200, 201, 204, 301, 400, 401, 403, 404, 409, 422, 501, 505])
    func otherStatusesAreAnswersToKeep(status: Int) {
        #expect(RetryPolicy.Failure(HTTPResponse(status: status)) == nil)
    }

    @Test func aRateLimitedAnswerCarriesTheHint() {
        let withHint = HTTPResponse(status: 429, headers: ["Retry-After": "2"])
        #expect(RetryPolicy.Failure(withHint) == .responded(retryAfter: .seconds(2)))
        #expect(RetryPolicy.Failure(HTTPResponse(status: 429)) == .responded(retryAfter: nil))
    }

    @Test func aServiceUnavailableAnswerCanCarryAHintToo() {
        let response = HTTPResponse(status: 503, headers: ["retry-after": "1"])
        #expect(RetryPolicy.Failure(response) == .responded(retryAfter: .seconds(1)))
    }

    @Test(arguments: [
        (APIError.offline as any Error, RetryPolicy.Failure.offline),
        (APIError.timeout as any Error, .timeout),
        (URLError(.timedOut) as any Error, .timeout),
        (URLError(.networkConnectionLost) as any Error, .offline)
    ])
    func retryableErrors(error: any Error, expected: RetryPolicy.Failure) {
        #expect(RetryPolicy.Failure(error) == expected)
    }

    @Test(arguments: [
        CancellationError() as any Error,
        URLError(.cancelled) as any Error,
        APIError.transport(code: -1200) as any Error,
        APIError.decoding as any Error,
        APIError.invalidResponse as any Error,
        APIError.sessionExpired as any Error,
        URLError(.secureConnectionFailed) as any Error
    ])
    func errorsThatMustNeverBeRetried(error: any Error) {
        #expect(RetryPolicy.Failure(error) == nil)
    }
}
