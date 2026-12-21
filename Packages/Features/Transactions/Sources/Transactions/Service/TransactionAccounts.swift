import Core

/// An account as this feature needs it.
struct FeedAccount: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
}

/// Where the list of accounts comes from. The app answers it from the Accounts feature.
typealias AccountsProvider = @Sendable () async throws -> [FeedAccount]
