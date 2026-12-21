import Foundation

/// What the use cases need from storage and the server.
protocol AccountsRepository: Sendable {
    /// What was saved last time. Nil when nothing was ever saved.
    func cached() async -> AccountsSnapshot?
    /// Reads from the server and saves. Throws `AppError` or `CancellationError`.
    func refresh() async throws -> AccountsSnapshot
}
