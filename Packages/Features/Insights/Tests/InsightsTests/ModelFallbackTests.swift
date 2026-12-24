import Foundation
import Testing
@testable import Insights

private struct ScriptedModel: ModelInterpreter {
    var state = ModelStatus.available
    var result: Result<[String]?, any Error> = .success(["Rent"])
    func status(for question: String) -> ModelStatus { state }
    func categories(in question: String) async throws -> [String]? { try result.get() }
}

struct ModelFallbackTests {
    private func outcome(_ question: String, _ model: ScriptedModel) async throws -> AskOutcome {
        var useCase = AnswerSpendingQuestionUseCase(
            repository: OneRowLedger(), rules: RulesInterpreter(), model: model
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
        "delete my data", "who won the match yesterday",
        "how much did I spend last year", "how much did I spend yesterday", "how much did I spend this week",
        "how much did I spend at Vapiano in october", "how much did I spend at Dean and David",
        "how much did I spend on trips to Rome", "is my flat nice"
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

    /// The dates and the kind of answer are read by code, so the model cannot get them wrong.
    @Test func theModelOnlyNamesTheCategory() async throws {
        let found = answer(try await outcome("average flat costs last month", ScriptedModel()))
        #expect(found?.query.categories == ["Rent"])
        #expect(found?.query.range == day("2026-11-01")..<day("2026-12-01"))
        #expect(found?.query.aggregate == .average)
    }

    @Test(arguments: [
        nil, [], ["Rent", "Utilities"], ["Income"]
    ] as [[String]?])
    func aModelThatNamesNothingOrTooMuchMeansUnclear(categories: [String]?) async throws {
        let model = ScriptedModel(result: .success(categories))
        #expect(try await outcome("what did my flat cost me", model) == .unclear(.available))
    }

    @Test func aModelCannotDropACategoryTheRulesRead() async throws {
        let dropped = ScriptedModel(result: .success(["Entertainment"]))
        let kept = ScriptedModel(result: .success(["Entertainment", "Rent"]))
        #expect(try await outcome("how much did films and rent cost", dropped) == .unclear(.available))
        #expect(answer(try await outcome("how much did films and rent cost", kept))?.usedModel == true)
    }

    /// The total for one of two things asked about would look right and be too small.
    @Test(arguments: [
        ("how much did I spend on films and medicine", "Health"),
        ("how much did I spend on restaurants and films", "Dining")
    ])
    func aModelThatLeavesAThingOutMeansUnclear(question: String, named: String) async throws {
        let model = ScriptedModel(result: .success([named]))
        #expect(try await outcome(question, model) == .unclear(.available))
        let both = ScriptedModel(result: .success([named, "Entertainment"]))
        #expect(answer(try await outcome(question, both))?.query.categories == [named, "Entertainment"])
    }

    @Test func aFailingOrInvalidModelMeansUnclear() async throws {
        let failing = ScriptedModel(result: .failure(CocoaError(.featureUnsupported)))
        let invalid = ScriptedModel(result: .success(["Pizza"]))
        #expect(try await outcome("what did my flat cost me", failing) == .unclear(.available))
        #expect(try await outcome("what did my flat cost me", invalid) == .unclear(.available))
    }
}
