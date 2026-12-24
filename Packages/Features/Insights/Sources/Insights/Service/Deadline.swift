/// Limits how long the app waits for a model.
enum Deadline {
    struct Passed: Error {}

    /// Measured answers took 1 to 5 seconds in the simulator (ADR 018). This leaves room for a slower phone.
    static let model = Duration.seconds(10)
    /// Shorter, because the keywords already have an answer that is waiting to be shown.
    static let suggestion = Duration.seconds(4)

    /// Stops waiting after `limit`, or when the caller is cancelled, even if `work` ignores cancellation.
    /// A task group would not do: it waits for every child before it returns.
    static func run<Value: Sendable>(
        _ limit: Duration, _ work: @escaping @Sendable () async throws -> Value
    ) async throws -> Value {
        let (results, continuation) = AsyncThrowingStream<Value, any Error>.makeStream()
        let job = Task {
            do {
                try await continuation.yield(work())
            } catch {
                continuation.finish(throwing: error)
            }
        }
        let timer = Task {
            try await Task.sleep(for: limit)
            continuation.finish(throwing: Passed())
        }
        defer {
            job.cancel()
            timer.cancel()
        }
        for try await value in results { return value }
        throw CancellationError()
    }
}
