import Foundation
import Observation

/// One question to the bank at a time. The answer stays until another question is asked, and it is never saved.
@MainActor
@Observable
final class BankAssistantViewModel {
    enum State: Equatable {
        case idle
        /// Nil until the bank says what it is looking up.
        case asking(BankLookUp?)
        case answered(BankAnswer)
        case failed(BankProblem)
    }

    private(set) var state = State.idle
    var hasAnswer: Bool { if case .answered = state { true } else { false } }
    private let ask: AskBankUseCase
    private let onEvent: @MainActor (InsightsEvent) -> Void
    private var running: Task<Void, Never>?

    init(ask: AskBankUseCase, onEvent: @escaping @MainActor (InsightsEvent) -> Void = { _ in }) {
        self.ask = ask
        self.onEvent = onEvent
    }

    @discardableResult
    func ask(_ question: String) -> Task<Void, Never> {
        running?.cancel()
        state = .asking(nil)
        let task = Task {
            let ending: State
            do {
                ending = try await .answered(ask.execute(question) { [weak self] in await self?.isLookingUp($0) })
            } catch {
                ending = .failed(error as? BankProblem ?? .unknown)
            }
            // A stopped question may still end. Its answer belongs to nobody.
            guard !Task.isCancelled else { return }
            state = ending
            if case .answered = ending { onEvent(.bankAnswered) } else { onEvent(.bankFailed) }
        }
        running = task
        return task
    }

    /// Also when another question is asked: the answer to the old one must not stand below the new one.
    func stop() {
        running?.cancel()
        running = nil
        state = .idle
    }

    private func isLookingUp(_ lookUp: BankLookUp) {
        guard !Task.isCancelled, case .asking = state else { return }
        state = .asking(lookUp)
    }
}
