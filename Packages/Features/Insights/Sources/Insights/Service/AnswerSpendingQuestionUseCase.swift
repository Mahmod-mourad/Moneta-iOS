import Foundation

struct SpendingAnswer: Equatable, Sendable {
    let query: SpendingQuery
    let figures: [SpendingFigure]
    let isStale: Bool
}

enum AskOutcome: Equatable, Sendable {
    case answer(SpendingAnswer)
    case unclear
    /// The history does not reach back far enough, so no number is shown.
    case incomplete
}

struct AnswerSpendingQuestionUseCase: Sendable {
    let repository: any LedgerRepository
    let interpreter: any QuestionInterpreter
    var now: @Sendable () -> Date = { Date() }
    var calendar = Calendar(identifier: .gregorian)

    func execute(_ question: String) async throws -> AskOutcome {
        let today = now()
        let context = QuestionContext(
            merchants: Array(Set(try await repository.ledger(since: today).entries.map(\.merchant))),
            accounts: try await repository.accounts()
        )
        guard let proposal = try await interpreter.interpret(question, context: context) else { return .unclear }
        let validator = QueryValidator(context: context, resolver: PeriodResolver(now: today, calendar: calendar))
        guard let query = validator.query(from: proposal) else { return .unclear }
        let ledger = try await repository.ledger(since: query.range.lowerBound)
        try Task.checkCancellation()
        guard ledger.isComplete else { return .incomplete }
        let figures = QueryEngine.run(query, on: ledger.entries)
        return .answer(SpendingAnswer(query: query, figures: figures, isStale: ledger.isStale))
    }
}
