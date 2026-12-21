/// Loads everything older, so that a filter or a sort sees the whole history.
struct LoadHistoryUseCase: Sendable {
    let repository: any TransactionsRepository
    /// How many pages between two updates of the screen.
    var pagesPerUpdate = 5

    /// Yields the list as it grows and ends when there is nothing older. A failure ends the stream
    /// with the error, after what was loaded has been delivered.
    func execute() -> AsyncThrowingStream<FeedSnapshot, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var hasMore = true
                    var pages = 0
                    while hasMore {
                        try Task.checkCancellation()
                        hasMore = try await repository.backfill()
                        pages += 1
                        if pages.isMultiple(of: pagesPerUpdate) || !hasMore {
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
