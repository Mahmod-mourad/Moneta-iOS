import Foundation
import Synchronization
import Testing
@testable import Insights

/// Each question waits until the test answers it. It does not notice that it was cancelled, like a late answer.
private final class SlowBank: BankAssistant {
    private struct Asked {
        let onLookUp: @Sendable (BankLookUp) async -> Void
        let answer: CheckedContinuation<BankAnswer, any Error>
    }

    private let waiting = Mutex<[Asked]>([])
    var count: Int { waiting.withLock { $0.count } }

    func ask(
        _ question: String, timeZone: TimeZone, onLookUp: @escaping @Sendable (BankLookUp) async -> Void
    ) async throws -> BankAnswer {
        try await withCheckedThrowingContinuation { answer in
            waiting.withLock { $0.append(Asked(onLookUp: onLookUp, answer: answer)) }
        }
    }

    func lookUp(_ lookUp: BankLookUp, question: Int) async {
        await waiting.withLock { $0[question].onLookUp }(lookUp)
    }

    func end(_ question: Int, with result: Result<BankAnswer, any Error>) {
        waiting.withLock { $0[question].answer }.resume(with: result)
    }
}

@MainActor
struct BankAssistantViewModelTests {
    private let bank = SlowBank()
    private let answer = BankAnswer(text: "Done.", figures: [], hasUnreadable: false)

    private func viewModel(onEvent: @escaping @MainActor (InsightsEvent) -> Void = { _ in }) -> BankAssistantViewModel {
        BankAssistantViewModel(ask: AskBankUseCase(assistant: bank), onEvent: onEvent)
    }

    private func arrival(of count: Int) async { while bank.count < count { await Task.yield() } }

    @Test(.timeLimit(.minutes(1))) func showsTheStepsAndThenTheAnswer() async {
        var events: [InsightsEvent] = []
        let viewModel = viewModel { events.append($0) }
        #expect(viewModel.state == .idle)
        let asking = viewModel.ask("How much?")
        #expect(viewModel.state == .asking(nil))
        await arrival(of: 1)
        await bank.lookUp(.budgets, question: 0)
        #expect(viewModel.state == .asking(.budgets))
        #expect(!viewModel.hasAnswer)
        bank.end(0, with: .success(answer))
        await asking.value
        #expect(viewModel.state == .answered(answer))
        #expect(viewModel.hasAnswer)
        // After the answer nothing goes back to "looking it up".
        await bank.lookUp(.help, question: 0)
        #expect(viewModel.state == .answered(answer))
        #expect(events == [.bankAnswered])
    }

    @Test(.timeLimit(.minutes(1))) func namesTheProblem() async {
        var events: [InsightsEvent] = []
        let viewModel = viewModel { events.append($0) }
        for (index, error) in [BankProblem.busy as any Error, CocoaError(.fileNoSuchFile)].enumerated() {
            let asking = viewModel.ask("How much?")
            await arrival(of: index + 1)
            bank.end(index, with: .failure(error))
            await asking.value
            #expect(viewModel.state == .failed(error as? BankProblem ?? .unknown))
        }
        #expect(events == [.bankFailed, .bankFailed])
    }

    /// The answer to a question that was given up must not stand under another one.
    @Test(.timeLimit(.minutes(1))) func aLateAnswerIsIgnored() async {
        var events: [InsightsEvent] = []
        let viewModel = viewModel { events.append($0) }
        let stopped = viewModel.ask("First?")
        await arrival(of: 1)
        viewModel.stop()
        bank.end(0, with: .success(answer))
        await stopped.value
        #expect(viewModel.state == .idle)
        #expect(events.isEmpty)
    }
}
