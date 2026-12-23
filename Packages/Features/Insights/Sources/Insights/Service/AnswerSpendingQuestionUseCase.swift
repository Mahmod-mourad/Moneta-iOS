import Foundation

struct SpendingAnswer: Equatable, Sendable {
    let query: SpendingQuery
    let figures: [SpendingFigure]
    let isStale: Bool
    /// True when a model read the question, so the screen says to check it.
    let usedModel: Bool
}

enum AskOutcome: Equatable, Sendable {
    case answer(SpendingAnswer)
    /// The status says why no model helped, when that is the reason.
    case unclear(ModelStatus)
    /// The history does not reach back far enough, so no number is shown.
    case incomplete
}

struct AnswerSpendingQuestionUseCase: Sendable {
    let repository: any LedgerRepository
    let rules: any QuestionInterpreter
    var model: (any ModelInterpreter)?
    var now: @Sendable () -> Date = { Date() }
    var calendar = Calendar.spending

    func execute(_ question: String) async throws -> AskOutcome {
        let today = now()
        let context = QuestionContext(
            merchants: Array(Set(try await repository.ledger(since: today).entries.map(\.merchant))),
            accounts: try await repository.accounts()
        )
        let validator = QueryValidator(context: context, resolver: PeriodResolver(now: today, calendar: calendar))
        let read = try await interpret(question, context: context)
        guard let proposal = read.proposal, let query = validator.query(from: proposal) else {
            return .unclear(model?.status(for: question) ?? .available)
        }
        let ledger = try await repository.ledger(since: query.range.lowerBound)
        try Task.checkCancellation()
        guard ledger.isComplete else { return .incomplete }
        let figures = QueryEngine.run(query, on: ledger.entries)
        return .answer(SpendingAnswer(
            query: query, figures: figures, isStale: ledger.isStale, usedModel: read.usedModel
        ))
    }

    /// Fixed rules first. The model only names categories for everyday words in a question that code has
    /// read in full otherwise. Its failure means "unclear".
    private func interpret(
        _ question: String, context: QuestionContext
    ) async throws -> (proposal: QueryProposal?, usedModel: Bool) {
        if let proposal = try await rules.interpret(question, context: context) { return (proposal, false) }
        guard let model, model.status(for: question) == .available,
              let draft = RulesQuestionParser(context: context).draft(question) else { return (nil, false) }
        do {
            return (try await model.categories(in: question).flatMap(draft.completed), true)
        } catch {
            try Task.checkCancellation()
            return (nil, false)
        }
    }
}
