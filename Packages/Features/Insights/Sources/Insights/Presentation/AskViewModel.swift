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
    /// The question that `state` belongs to. The field may say something else by now.
    private(set) var asked = ""
    private let answer: AnswerSpendingQuestionUseCase
    private var running: Task<Void, Never>?
    private let onEvent: @MainActor (InsightsEvent) -> Void

    init(answer: AnswerSpendingQuestionUseCase, onEvent: @escaping @MainActor (InsightsEvent) -> Void = { _ in }) {
        self.onEvent = onEvent
        self.answer = answer
    }

    private var trimmed: String { question.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canAsk: Bool { !trimmed.isEmpty }

    private func finish(_ state: State, _ event: InsightsEvent) {
        self.state = state
        onEvent(event)
    }

    /// A new question cancels the one before it.
    @discardableResult
    func ask() -> Task<Void, Never>? {
        let text = trimmed
        guard !text.isEmpty else { return nil }
        running?.cancel()
        asked = text
        state = .loading
        let task = Task {
            do {
                let outcome = try await answer.execute(text)
                if !Task.isCancelled { finish(.done(outcome), InsightsEvent(outcome)) }
            } catch {
                if !Task.isCancelled { finish(.failed, .questionFailed) }
            }
        }
        running = task
        return task
    }
}
