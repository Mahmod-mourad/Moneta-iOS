import Core
import DesignSystem
import Foundation
import MonetaNetworking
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
    public let isComplete: Bool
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
    private let bank: BankAssistantViewModel
    private let suggest: SuggestCategoryUseCase
    private let aiSetting: AISettingViewModel
    private let onEvent: @MainActor (InsightsEvent) -> Void

    public init(
        client: APIClient,
        history: @escaping @Sendable (Date) async throws -> InsightsHistory,
        accounts: @escaping @Sendable () async throws -> [InsightsAccount],
        defaults: UserDefaults = .standard,
        onEvent: @escaping @MainActor (InsightsEvent) -> Void = { _ in }
    ) {
        self.onEvent = onEvent
        let setting = UserDefaultsAISettingRepository(defaults: defaults)
        var model: any ModelInterpreter = OnDeviceInterpreter()
        var categorizer: any ModelCategorizer = OnDeviceCategorizer()
        #if DEBUG
            if let standIn = StandInModel.requested() { (model, categorizer) = (standIn, standIn) }
        #endif
        aiSetting = AISettingViewModel(manage: ManageAISettingUseCase(repository: setting, model: model))
        suggest = SuggestCategoryUseCase(model: categorizer, setting: setting)
        let repository = ClosureLedgerRepository(history: history, directory: accounts)
        summary = SummaryViewModel(summarize: SummarizeMonthUseCase(repository: repository))
        ask = AskViewModel(answer: AnswerSpendingQuestionUseCase(
            repository: repository,
            rules: RulesInterpreter(),
            model: model,
            setting: setting
        ), onEvent: onEvent)
        bank = BankAssistantViewModel(
            ask: AskBankUseCase(assistant: RemoteBankAssistant(client: client)), onEvent: onEvent
        )
    }

    /// The button that leads to the Ask screen.
    public func makeEntry(action: @escaping () -> Void) -> some View {
        DSLinkRow(
            Text("insights.ask.title", bundle: .module), systemImage: "questionmark.bubble", action: action
        )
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
        var save = accept
        #if DEBUG
            if StandInModel.failsToSave() { save = { _ in throw CocoaError(.fileWriteUnknown) } }
        #endif
        return SuggestionCard(viewModel: SuggestionViewModel(
            suggest: suggest, merchant: merchant, current: category, accept: save, onEvent: onEvent
        ), category: category)
        .id(transactionID)
    }

    /// Whether the person allows the on-device model, for the export of their data.
    public var isModelAllowed: Bool { aiSetting.isOn }

    /// The switch that turns the on-device model off, for the Settings screen.
    public func makeSettingsSection() -> some View {
        AISettingView(viewModel: aiSetting)
    }

    public func makeAskScreen() -> some View {
        AskView(viewModel: ask, summary: summary, bank: bank)
    }
}
