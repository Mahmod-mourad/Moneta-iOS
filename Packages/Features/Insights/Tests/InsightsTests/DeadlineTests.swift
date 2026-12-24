import Foundation
import Testing
@testable import Insights

/// Does not return until the test lets it, and ignores cancellation, as a stuck model might.
private struct StuckModel: ModelInterpreter, ModelCategorizer {
    func status(for question: String) -> ModelStatus { .available }
    func categories(in question: String) async throws -> [String]? { await stuck(); return ["Rent"] }
    func category(for merchant: String) async throws -> String? { await stuck(); return "Travel" }

    private func stuck() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) { continuation.resume() }
        }
    }
}

@Suite(.timeLimit(.minutes(1)))
struct DeadlineTests {
    private let clock = ContinuousClock()

    @Test func workThatIsFastEnoughKeepsItsResultAndItsError() async throws {
        #expect(try await Deadline.run(.seconds(30)) { 7 } == 7)
        await #expect(throws: CocoaError.self) {
            try await Deadline.run(.seconds(30)) { throw CocoaError(.featureUnsupported) }
        }
    }

    @Test func aStuckModelStopsBeingWaitedFor() async throws {
        var useCase = AnswerSpendingQuestionUseCase(
            repository: OneRowLedger(), rules: RulesInterpreter(), model: StuckModel()
        )
        useCase.modelLimit = .milliseconds(50)
        let start = clock.now
        #expect(try await useCase.execute("what did my flat cost me") == .unclear(.tookTooLong))
        #expect(clock.now - start < .seconds(4))
    }

    @Test func aStuckModelLeavesTheKeywordSuggestion() async throws {
        let useCase = SuggestCategoryUseCase(model: StuckModel(), modelLimit: .milliseconds(50))
        let start = clock.now
        let found = try await useCase.execute(merchant: "Central Pharmacy", current: "Uncategorized")
        #expect(found == CategorySuggestion(category: "Health", confidence: .medium, usedModel: false))
        #expect(clock.now - start < .seconds(4))
    }

    @Test func cancellingTheCallerStopsTheWaitAtOnce() async throws {
        let start = clock.now
        let task = Task { try await Deadline.run(.seconds(30)) { try await StuckModel().categories(in: "") } }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(clock.now - start < .seconds(4))
    }
}
