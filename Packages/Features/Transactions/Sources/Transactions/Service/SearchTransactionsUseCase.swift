import Core

struct SearchResult: Equatable, Sendable {
    let rows: [Transaction]
    /// The server could not be asked, so only saved rows were searched.
    let savedOnly: Bool
    /// The server has older matches than the ones shown.
    var truncated = false
}

struct SearchTransactionsUseCase: Sendable {
    let repository: any TransactionsRepository
    let accounts: AccountsProvider

    /// Throws `CancellationError` when a newer search replaces this one, and `AppError` for
    /// failures that searching saved rows would hide.
    func execute(_ text: String) async throws -> SearchResult {
        do {
            let ids = try await accounts().map(\.id)
            return try await repository.search(text, accountIDs: ids)
        } catch let error as AppError where [.offline, .timeout, .serverUnavailable].contains(error) {
            try Task.checkCancellation()
            let saved = await repository.cached().rows.filter { $0.matches(text) }
            return SearchResult(rows: saved, savedOnly: true)
        }
    }
}
