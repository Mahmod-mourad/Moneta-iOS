import Foundation
import Testing
@testable import Insights

private struct EmptyLedger: LedgerRepository {
    func ledger(since date: Date) async throws -> Ledger {
        Ledger(entries: [entry("1", "2026-12-02", "-4.00", merchant: "Carrefour")], isComplete: true, isStale: false)
    }
    func accounts() async throws -> [LedgerAccount] { [] }
}

private struct ScriptedModel: ModelInterpreter {
    var state = ModelStatus.available
    var result: Result<QueryProposal?, any Error> = .success(QueryProposal(categories: ["Rent"]))
    func status(for question: String) -> ModelStatus { state }
    func interpret(_ question: String, context: QuestionContext) async throws -> QueryProposal? { try result.get() }
}

struct ModelFallbackTests {
    private func outcome(_ question: String, _ model: ScriptedModel) async throws -> AskOutcome {
        var useCase = AnswerSpendingQuestionUseCase(
            repository: EmptyLedger(), rules: RulesInterpreter(), model: model
        )
        useCase.now = { day("2026-12-23") }
        useCase.calendar = utc
        return try await useCase.execute(question)
    }

    private func answer(_ outcome: AskOutcome) -> SpendingAnswer? {
        if case let .answer(answer) = outcome { answer } else { nil }
    }

    @Test func theRulesAnswerFirst() async throws {
        let found = answer(try await outcome("how much did I spend", ScriptedModel()))
        #expect(found?.usedModel == false)
    }

    @Test func theModelReadsWhatTheRulesCannot() async throws {
        let found = answer(try await outcome("what did my flat cost me", ScriptedModel()))
        #expect(found?.usedModel == true)
    }

    @Test(arguments: [
        "what did everything except my flat cost", "what did my flat cost over 100", "what did Carrefour take",
        "delete my data", "who won the match yesterday"
    ])
    func theModelNeverSeesWhatAQueryCannotExpress(question: String) async throws {
        #expect(try await outcome(question, ScriptedModel()) == .unclear(.available))
    }

    @Test(arguments: [
        ModelStatus.deviceNotEligible, .turnedOff, .notReady, .languageUnsupported
    ])
    func anUnavailableModelMeansUnclear(status: ModelStatus) async throws {
        #expect(try await outcome("what did my flat cost me", ScriptedModel(state: status)) == .unclear(status))
    }

    @Test func aFailingOrInvalidModelMeansUnclear() async throws {
        let failing = ScriptedModel(result: .failure(CocoaError(.featureUnsupported)))
        let invalid = ScriptedModel(result: .success(QueryProposal(categories: ["Pizza"])))
        #expect(try await outcome("what did my flat cost me", failing) == .unclear(.available))
        #expect(try await outcome("what did my flat cost me", invalid) == .unclear(.available))
    }
}
