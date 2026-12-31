/// Everything the app may count. No case can carry text, a number or a date, so an amount, a name or an
/// IBAN cannot be recorded by mistake: it would not compile (ADR 024).
public enum AnalyticsEvent: Hashable, Sendable, CaseIterable {
    public enum Screen: String, Sendable, CaseIterable {
        case home, transactions, transfer, settings, ask
    }

    public enum TransferOutcome: String, Sendable, CaseIterable {
        /// `refused` never became a transfer. `declined` did, and the bank turned it down later. `unknown` means
        /// that sending got no answer: one transfer can be counted there, even twice, and then as `completed`.
        case completed, refused, declined, unknown
    }

    public enum QuestionOutcome: String, Sendable, CaseIterable {
        case answeredByRules, answeredWithModel, unclear, incomplete, failed, answeredByBank, bankFailed
    }

    public enum SuggestionChoice: String, Sendable, CaseIterable {
        case accepted, dismissed
    }

    /// The signed-in app opened, after a sign-in or a restored session.
    case sessionOpened
    /// The screen came up. Unlocking the app counts it again.
    case screen(Screen)
    case transfer(TransferOutcome)
    case question(QuestionOutcome)
    case suggestion(SuggestionChoice)

    public static var allCases: [AnalyticsEvent] {
        [.sessionOpened] + Screen.allCases.map(Self.screen) + TransferOutcome.allCases.map(Self.transfer)
            + QuestionOutcome.allCases.map(Self.question) + SuggestionChoice.allCases.map(Self.suggestion)
    }

    /// The only thing that is written down.
    public var name: String {
        switch self {
        case .sessionOpened: "sessionOpened"
        case let .screen(screen): "screen.\(screen.rawValue)"
        case let .transfer(outcome): "transfer.\(outcome.rawValue)"
        case let .question(outcome): "question.\(outcome.rawValue)"
        case let .suggestion(choice): "suggestion.\(choice.rawValue)"
        }
    }
}
