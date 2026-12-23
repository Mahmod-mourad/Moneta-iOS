import Foundation
import Observation

@MainActor
@Observable
final class AskViewModel {
    enum State: Equatable {
        case idle, loading, failed
        case done(AskOutcome)
    }

    var question = ""
    private(set) var state = State.idle
    private let answer: AnswerSpendingQuestionUseCase
    private var running: Task<Void, Never>?

    init(answer: AnswerSpendingQuestionUseCase) {
        self.answer = answer
    }

    private var trimmed: String { question.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canAsk: Bool { !trimmed.isEmpty }

    /// A new question cancels the one before it.
    @discardableResult
    func ask() -> Task<Void, Never>? {
        let text = trimmed
        guard !text.isEmpty else { return nil }
        running?.cancel()
        state = .loading
        let task = Task {
            do {
                let outcome = try await answer.execute(text)
                if !Task.isCancelled { state = .done(outcome) }
            } catch {
                if !Task.isCancelled { state = .failed }
            }
        }
        running = task
        return task
    }
}
