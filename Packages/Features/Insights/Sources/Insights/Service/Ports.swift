import Foundation

struct Ledger: Equatable, Sendable {
    let entries: [LedgerEntry]
    let isComplete: Bool
    let isStale: Bool
}

/// The person's transactions and accounts. The app answers it from the other features.
protocol LedgerRepository: Sendable {
    func ledger(since date: Date) async throws -> Ledger
    func accounts() async throws -> [LedgerAccount]
}

/// Whether the person lets the app use a model. On until they turn it off.
protocol AISettingRepository: Sendable {
    var isOn: Bool { get }
    func setOn(_ isOn: Bool)
}

/// A language model that can name the categories in a question. What it returns is untrusted.
protocol ModelInterpreter: Sendable {
    func status(for question: String) -> ModelStatus
    /// Nil when it cannot tell.
    func categories(in question: String) async throws -> [String]?
}

/// Turns a question into a proposal. Nil means it did not understand. What it returns is untrusted.
protocol QuestionInterpreter: Sendable {
    func interpret(_ question: String, context: QuestionContext) async throws -> QueryProposal?
}
