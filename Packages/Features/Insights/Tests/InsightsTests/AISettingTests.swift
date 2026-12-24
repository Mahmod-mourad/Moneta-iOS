import Foundation
import Synchronization
import Testing
@testable import Insights

private final class CountingModel: ModelInterpreter, ModelCategorizer {
    private let count = Mutex(0)
    var calls: Int { count.withLock { $0 } }

    func status(for question: String) -> ModelStatus { .available }
    func categories(in question: String) async throws -> [String]? {
        count.withLock { $0 += 1 }
        return ["Rent"]
    }

    func category(for merchant: String) async throws -> String? {
        count.withLock { $0 += 1 }
        return "Health"
    }
}

private struct FixedSetting: AISettingRepository {
    var isOn: Bool
    func setOn(_ isOn: Bool) {}
}

struct AISettingTests {
    private func defaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "insights.tests.\(UUID().uuidString)"))
    }

    private func outcome(_ question: String, isOn: Bool, model: CountingModel) async throws -> AskOutcome {
        var useCase = AnswerSpendingQuestionUseCase(
            repository: OneRowLedger(), rules: RulesInterpreter(), model: model, setting: FixedSetting(isOn: isOn)
        )
        useCase.now = { day("2026-12-23") }
        useCase.calendar = utc
        return try await useCase.execute(question)
    }

    @Test func itIsOnUntilThePersonTurnsItOffAndThenStaysOff() throws {
        let store = try defaults()
        #expect(UserDefaultsAISettingRepository(defaults: store).isOn)
        UserDefaultsAISettingRepository(defaults: store).setOn(false)
        #expect(!UserDefaultsAISettingRepository(defaults: store).isOn)
        UserDefaultsAISettingRepository(defaults: store).setOn(true)
        #expect(UserDefaultsAISettingRepository(defaults: store).isOn)
    }

    @Test func turnedOffMeansTheModelIsNeverAskedAndTheScreenSaysWhy() async throws {
        let model = CountingModel()
        #expect(try await outcome("what did my flat cost me", isOn: false, model: model) == .unclear(.switchedOff))
        #expect(model.calls == 0)
        _ = try await outcome("what did my flat cost me", isOn: true, model: model)
        #expect(model.calls == 1)
    }

    @Test func theRulesStillAnswerWhenItIsOff() async throws {
        let found = try await outcome("how much did I spend", isOn: false, model: CountingModel())
        guard case let .answer(answer) = found else { Issue.record("No answer: \(found)"); return }
        #expect(!answer.usedModel)
    }

    @Test func suggestionsUseOnlyKeywordsWhenItIsOff() async throws {
        let model = CountingModel()
        let useCase = SuggestCategoryUseCase(model: model, setting: FixedSetting(isOn: false))
        let found = try await useCase.execute(merchant: "Central Pharmacy", current: "Uncategorized")
        #expect(found == CategorySuggestion(category: "Health", confidence: .medium, usedModel: false))
        #expect(model.calls == 0)
    }

    @MainActor
    @Test func theToggleSavesTheChoice() throws {
        let store = try defaults()
        let useCase = ManageAISettingUseCase(
            repository: UserDefaultsAISettingRepository(defaults: store), model: CountingModel()
        )
        let viewModel = AISettingViewModel(manage: useCase)
        #expect(viewModel.isOn)
        viewModel.setOn(false)
        #expect(!viewModel.isOn)
        #expect(!AISettingViewModel(manage: useCase).isOn)
    }
}
