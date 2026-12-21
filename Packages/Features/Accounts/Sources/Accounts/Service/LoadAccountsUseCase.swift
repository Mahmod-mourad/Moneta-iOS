import Core
import Foundation

/// The accounts plus their total in the base currency.
struct AccountsOverview: Equatable, Sendable {
    let accounts: [Account]
    let total: Money?
    let updatedAt: Date
}

/// Saved data first, then fresh data from the server (stale-while-revalidate).
struct LoadAccountsUseCase: Sendable {
    let repository: any AccountsRepository

    /// Yields the saved overview, if there is one, and then the fresh one. A failed refresh ends
    /// the stream with the error, after the saved overview was already delivered.
    func execute() -> AsyncThrowingStream<AccountsOverview, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                if let saved = await repository.cached() {
                    continuation.yield(Self.overview(saved))
                }
                do {
                    continuation.yield(Self.overview(try await repository.refresh()))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func overview(_ snapshot: AccountsSnapshot) -> AccountsOverview {
        AccountsOverview(
            accounts: snapshot.accounts,
            total: snapshot.isComplete
                ? PortfolioTotal.of(snapshot.accounts, in: DemoExchangeRates.base, rates: DemoExchangeRates.toBase)
                : nil,
            updatedAt: snapshot.updatedAt
        )
    }
}
