import Foundation
import Synchronization
import Testing
@testable import Insights

/// Does not answer until the test lets it, and ignores cancellation, as a stuck model might.
private final class StuckModel: ModelInterpreter, ModelCategorizer {
    private struct State {
        var hasAnswered = false
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())

    /// Tests look at this and not at a clock: a slow machine changes the time, not the order of things.
    var hasAnswered: Bool { state.withLock { $0.hasAnswered } }

    func answer() {
        let waiting = state.withLock { state in
            defer { state = State(hasAnswered: true) }
            return state.waiting
        }
        waiting.forEach { $0.resume() }
    }

    func status(for question: String) -> ModelStatus { .available }
    func categories(in question: String) async throws -> [String]? { await stuck(); return ["Rent"] }
    func category(for merchant: String) async throws -> String? { await stuck(); return "Travel" }

    private func stuck() async {
        await withCheckedContinuation { continuation in
            let isLate = state.withLock { state in
                if !state.hasAnswered { state.waiting.append(continuation) }
                return state.hasAnswered
            }
            if isLate { return continuation.resume() }
            // So that code which waits for the model fails its test and does not hang it.
            DispatchQueue.global().asyncAfter(deadline: .now() + 40) { self.answer() }
        }
    }
}

@Suite(.timeLimit(.minutes(2)))
struct DeadlineTests {
    private let model = StuckModel()

    @Test func workThatIsFastEnoughKeepsItsResultAndItsError() async throws {
        #expect(try await Deadline.run(.seconds(30)) { 7 } == 7)
        await #expect(throws: CocoaError.self) {
            try await Deadline.run(.seconds(30)) { throw CocoaError(.featureUnsupported) }
        }
    }

    @Test func aStuckModelStopsBeingWaitedFor() async throws {
        var useCase = AnswerSpendingQuestionUseCase(
            repository: OneRowLedger(), rules: RulesInterpreter(), model: model
        )
        useCase.modelLimit = .milliseconds(50)
        #expect(try await useCase.execute("what did my flat cost me") == .unclear(.tookTooLong))
        #expect(!model.hasAnswered)
        model.answer()
    }

    @Test func aStuckModelLeavesTheKeywordSuggestion() async throws {
        let useCase = SuggestCategoryUseCase(model: model, modelLimit: .milliseconds(50))
        let found = try await useCase.execute(merchant: "Central Pharmacy", current: "Uncategorized")
        #expect(found == CategorySuggestion(category: "Health", confidence: .medium, usedModel: false))
        #expect(!model.hasAnswered)
        model.answer()
    }

    @Test func cancellingTheCallerStopsTheWaitAtOnce() async throws {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let task = Task { [model] in
            try await Deadline.run(.seconds(30)) {
                signal.yield()
                return try await model.categories(in: "")
            }
        }
        // The wait has begun, so this is a cancellation during it and not before it.
        for await _ in started { break }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(!model.hasAnswered)
        model.answer()
    }
}
