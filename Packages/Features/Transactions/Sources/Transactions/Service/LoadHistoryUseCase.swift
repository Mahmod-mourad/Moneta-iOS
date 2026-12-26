/// Loads everything older, so that a filter or a sort sees the whole history.
struct LoadHistoryUseCase: Sendable {
    let repository: any TransactionsRepository
    /// The screen is updated after this many pages, then after twice as many, and so on. Each update reads the
    /// whole list, so evenly spaced ones would cost more the longer the history is.
    var pagesBeforeFirstUpdate = 5

    /// Yields the list as it grows and ends when there is nothing older. A failure ends the stream
    /// with the error, after what was loaded has been delivered.
    func execute() -> AsyncThrowingStream<FeedSnapshot, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var hasMore = true
                    var pages = 0
                    var nextUpdate = pagesBeforeFirstUpdate
                    while hasMore {
                        try Task.checkCancellation()
                        hasMore = try await repository.backfill().hasMore
                        pages += 1
                        if pages == nextUpdate || !hasMore {
                            nextUpdate *= 2
                            continuation.yield(await repository.cached())
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.yield(await repository.cached())
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
