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
            let found = try await repository.search(text, accountIDs: ids)
            return await withOwnWords(text, found)
        } catch let error as AppError where [.offline, .timeout, .serverUnavailable].contains(error) {
            try Task.checkCancellation()
            let saved = await repository.cached().rows.filter { $0.matches(text) }
            return SearchResult(rows: saved, savedOnly: true)
        }
    }

    /// The server searches the bank's words only. What the person wrote is searched here, in the rows on the phone.
    private func withOwnWords(_ text: String, _ found: SearchResult) async -> SearchResult {
        let known = Set(found.rows.map(\.id))
        let own = await repository.cached().rows.filter { !known.contains($0.id) && $0.annotationMatches(text) }
        guard !own.isEmpty else { return found }
        return SearchResult(
            rows: (found.rows + own).sorted(by: Transaction.newestFirst), savedOnly: false, truncated: found.truncated
        )
    }
}
