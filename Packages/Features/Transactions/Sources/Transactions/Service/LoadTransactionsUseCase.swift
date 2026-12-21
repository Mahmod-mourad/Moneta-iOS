import Foundation

/// Saved rows first, then the newest page of every account.
struct LoadTransactionsUseCase: Sendable {
    let repository: any TransactionsRepository
    let accounts: AccountsProvider

    func execute() -> AsyncThrowingStream<FeedSnapshot, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let saved = await repository.cached()
                if !saved.rows.isEmpty { continuation.yield(saved) }
                do {
                    let ids = try await accounts().map(\.id)
                    continuation.yield(try await repository.refresh(accountIDs: ids))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// The next older rows.
struct LoadMoreTransactionsUseCase: Sendable {
    let repository: any TransactionsRepository

    func execute() async throws -> FeedSnapshot {
        try await repository.loadMore()
    }
}
