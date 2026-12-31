struct BankAnswer: Equatable, Sendable {
    /// Nil when the model wrote an amount that the bank did not give. The figures are the answer then.
    let text: String?
    let figures: [BankFigures]
    /// The bank sent figures that this version of the app cannot read.
    let hasUnreadable: Bool
}

/// What the bank is looking up. `other` for something that this version does not know.
enum BankLookUp: String, Equatable, Sendable, CaseIterable {
    case balances, spending, comparison, budgets, payments, help, other
}

enum BankProblem: String, Error, Equatable, Sendable, CaseIterable {
    /// This bank has no assistant.
    case notOffered
    /// Others are asking.
    case busy
    /// The language model does not answer.
    case unavailable
    /// This person has asked enough for now.
    case enoughAsked
    case offline, timeout, unknown
}
