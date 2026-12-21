import Foundation
@testable import MonetaNetworking
import Synchronization

/// Stands in for `Task.sleep` in tests. It returns at once and remembers how long it was asked to wait,
/// so retry tests take no real time and can check the exact delays.
final class SleepRecorder: Sendable {
    private let durations = Mutex<[Duration]>([])

    var recorded: [Duration] { durations.withLock { $0 } }

    func sleep(_ duration: Duration) async throws {
        durations.withLock { $0.append(duration) }
    }
}

/// Counts the attempt numbers a handler was called with.
final class AttemptRecorder: RequestHandler {
    private let attempts = Mutex<[Int]>([])
    private let next: any RequestHandler

    init(next: any RequestHandler) {
        self.next = next
    }

    var recorded: [Int] { attempts.withLock { $0 } }

    func handle(_ request: URLRequest, context: RequestContext) async throws -> HTTPResponse {
        attempts.withLock { $0.append(context.attempt) }
        return try await next.handle(request, context: context)
    }
}

/// Two durations are equal for a test when they differ by less than a microsecond.
func isClose(_ left: Duration, _ right: Duration) -> Bool {
    let difference = left - right
    return difference < .microseconds(1) && difference > .microseconds(-1)
}
