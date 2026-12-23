import Core
import DesignSystem
import Foundation
import SwiftUI

public struct InsightsTransaction: Sendable {
    let id: String
    let accountID: String
    let bookedAt: Date
    let merchant: String
    let category: String
    let amount: Money

    public init(
        id: String, accountID: String, bookedAt: Date, merchant: String, category: String, amount: Money
    ) {
        self.id = id
        self.accountID = accountID
        self.bookedAt = bookedAt
        self.merchant = merchant
        self.category = category
        self.amount = amount
    }
}

public struct InsightsHistory: Sendable {
    let transactions: [InsightsTransaction]
    let isComplete: Bool
    let isStale: Bool

    public init(transactions: [InsightsTransaction], isComplete: Bool, isStale: Bool) {
        self.transactions = transactions
        self.isComplete = isComplete
        self.isStale = isStale
    }
}

public struct InsightsAccount: Sendable {
    let id: String
    let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// The public entry point of the Insights feature. One instance serves one signed-in person.
@MainActor
public final class InsightsModule {
    private let ask: AskViewModel
    private let summary: SummaryViewModel
    private let suggest = SuggestCategoryUseCase(model: OnDeviceCategorizer())

    public init(
        history: @escaping @Sendable (Date) async throws -> InsightsHistory,
        accounts: @escaping @Sendable () async throws -> [InsightsAccount]
    ) {
        let repository = ClosureLedgerRepository(history: history, directory: accounts)
        summary = SummaryViewModel(summarize: SummarizeMonthUseCase(repository: repository))
        ask = AskViewModel(answer: AnswerSpendingQuestionUseCase(
            repository: repository,
            rules: RulesInterpreter(),
            model: OnDeviceInterpreter()
        ))
    }

    /// The button that leads to the Ask screen.
    public func makeEntry(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label {
                Text("insights.ask.title", bundle: .module)
            } icon: {
                Image(systemName: "questionmark.bubble")
            }
        }
        .buttonStyle(.ds(.secondary))
        .accessibilityIdentifier("insights.entry")
    }

    /// A card that offers a category for one transaction, or nothing. `accept` is only called
    /// when the person taps it.
    public func makeSuggestion(
        transactionID: String,
        merchant: String,
        category: String,
        accept: @escaping @MainActor (String) async throws -> Void
    ) -> some View {
        SuggestionCard(viewModel: SuggestionViewModel(
            suggest: suggest, merchant: merchant, current: category, accept: accept
        ))
        .id(transactionID)
    }

    public func makeAskScreen() -> some View {
        AskView(viewModel: ask, summary: summary)
    }
}
