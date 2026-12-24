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
    var setting: (any AISettingRepository)?
    var modelLimit = Deadline.model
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
            return .unclear(read.status)
        }
        let ledger = try await repository.ledger(since: query.range.lowerBound)
        try Task.checkCancellation()
        guard ledger.isComplete else { return .incomplete }
        let figures = QueryEngine.run(query, on: ledger.entries)
        return .answer(SpendingAnswer(
            query: query, figures: figures, isStale: ledger.isStale, usedModel: read.usedModel
        ))
    }

    private struct Reading {
        var proposal: QueryProposal?
        var usedModel = false
        var status = ModelStatus.available
    }

    private func status(for question: String) -> ModelStatus {
        guard let model else { return .available }
        return setting?.isOn ?? true ? model.status(for: question) : .switchedOff
    }

    /// Fixed rules first. The model only names categories for everyday words in a question that code has
    /// read in full otherwise. Its failure means "unclear".
    private func interpret(_ question: String, context: QuestionContext) async throws -> Reading {
        if let proposal = try await rules.interpret(question, context: context) { return Reading(proposal: proposal) }
        let status = status(for: question)
        guard let model, status == .available,
              let draft = RulesQuestionParser(context: context).draft(question) else { return Reading(status: status) }
        do {
            let categories = try await Deadline.run(modelLimit) { try await model.categories(in: question) }
            return Reading(proposal: categories.flatMap(draft.completed), usedModel: true)
        } catch {
            try Task.checkCancellation()
            return Reading(status: error is Deadline.Passed ? .tookTooLong : .available)
        }
    }
}
