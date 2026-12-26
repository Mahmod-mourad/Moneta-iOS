import Core
import Foundation
import Synchronization
import Testing
@testable import Insights

/// Each question waits until the test releases it.
private final class HeldLedger: LedgerRepository {
    private let waiting = Mutex<[CheckedContinuation<Void, Never>]>([])
    var held: Int { waiting.withLock { $0.count } }

    func release() { waiting.withLock { $0.removeFirst() }.resume() }

    func ledger(since date: Date) async throws -> Ledger {
        await withCheckedContinuation { continuation in waiting.withLock { $0.append(continuation) } }
        return Ledger(entries: [], isComplete: true, isStale: false)
    }

    func accounts() async throws -> [LedgerAccount] { [] }
}

private struct BrokenLedger: LedgerRepository {
    func ledger(since date: Date) async throws -> Ledger { throw AppError.unknown }
    func accounts() async throws -> [LedgerAccount] { [] }
}

@MainActor
struct ViewModelTests {
    private func ask(_ repository: any LedgerRepository) -> AskViewModel {
        AskViewModel(answer: AnswerSpendingQuestionUseCase(repository: repository, rules: RulesInterpreter()))
    }

    @Test(.timeLimit(.minutes(1))) func aNewQuestionReplacesTheOldOne() async throws {
        let ledger = HeldLedger()
        let viewModel = ask(ledger)
        viewModel.question = "how much did I spend on rent"
        let first = try #require(viewModel.ask())
        while ledger.held < 1 { await Task.yield() }
        viewModel.question = "what is the weather"
        let second = try #require(viewModel.ask())
        while ledger.held < 2 { await Task.yield() }

        // The old question finishes too, and must not replace the new one.
        let drain = Task { while !Task.isCancelled { if ledger.held > 0 { ledger.release() }; await Task.yield() } }
        await first.value
        await second.value
        drain.cancel()
        #expect(viewModel.state == .done(.unclear(.available)))
    }

    @Test func aBlankQuestionIsNotAskedAndAFailureIsShown() async {
        let viewModel = ask(BrokenLedger())
        viewModel.question = "  "
        #expect(!viewModel.canAsk)
        #expect(viewModel.ask() == nil)
        #expect(viewModel.state == .idle)
        viewModel.question = "how much did I spend"
        await viewModel.ask()?.value
        #expect(viewModel.state == .failed)
    }

    @Test func aFinishedQuestionIsReportedWithoutItsText() async {
        var events: [InsightsEvent] = []
        let ask = { (repository: any LedgerRepository) in
            AskViewModel(answer: AnswerSpendingQuestionUseCase(repository: repository, rules: RulesInterpreter())) {
                events.append($0)
            }
        }
        for (ledger, question) in [
            (OneRowLedger(), "how much did I spend"), (OneRowLedger(), "delete my data"),
            (BrokenLedger(), "how much did I spend")
        ] as [(any LedgerRepository, String)] {
            let viewModel = ask(ledger)
            viewModel.question = question
            await viewModel.ask()?.value
        }
        #expect(events == [.questionAnswered(usedModel: false), .questionUnclear, .questionFailed])
    }

    @Test func aFailedSummaryIsHidden() async {
        let viewModel = SummaryViewModel(summarize: SummarizeMonthUseCase(repository: BrokenLedger()))
        await viewModel.load()
        #expect(viewModel.summary == nil)
    }

    @Test func nothingIsSavedBeforeAcceptAndARetryClearsTheFailure() async {
        var saved: [String] = []
        var fails = true
        var events: [InsightsEvent] = []
        let viewModel = SuggestionViewModel(
            suggest: SuggestCategoryUseCase(), merchant: "Central Pharmacy", current: "Uncategorized",
            accept: { category in
                if fails { throw AppError.unknown }
                saved.append(category)
            },
            onEvent: { events.append($0) }
        )
        await viewModel.load()
        #expect(viewModel.suggestion?.category == "Health")
        #expect(saved.isEmpty)

        await viewModel.accept()
        #expect(viewModel.failed)
        #expect(viewModel.suggestion != nil)
        #expect(viewModel.accepted == nil)

        fails = false
        await viewModel.accept()
        #expect(saved == ["Health"])
        #expect(events == [.suggestionAccepted])
        #expect(!viewModel.failed)
        #expect(viewModel.accepted == "Health")
        #expect(viewModel.suggestion == nil)
    }

    @Test func aSuggestionGoesWhenThePersonChoseACategoryThemselves() async {
        let viewModel = SuggestionViewModel(
            suggest: SuggestCategoryUseCase(), merchant: "Central Pharmacy", current: "Uncategorized", accept: { _ in }
        )
        await viewModel.load()
        viewModel.categoryChanged(to: "Uncategorized")
        #expect(viewModel.suggestion != nil)
        viewModel.categoryChanged(to: "Groceries")
        #expect(viewModel.suggestion == nil)
        await viewModel.load()
        #expect(viewModel.suggestion == nil)
        #expect(viewModel.accepted == nil)
    }

    @Test func aRejectedSuggestionSavesNothingAndStaysAway() async {
        var saved: [String] = []
        var events: [InsightsEvent] = []
        let viewModel = SuggestionViewModel(
            suggest: SuggestCategoryUseCase(), merchant: "Central Pharmacy", current: "Uncategorized",
            accept: { saved.append($0) }, onEvent: { events.append($0) }
        )
        await viewModel.load()
        viewModel.dismiss()
        await viewModel.accept()
        await viewModel.load()
        #expect(events == [.suggestionDismissed])
        #expect(saved.isEmpty)
        #expect(viewModel.suggestion == nil)
    }
}
