import Foundation

/// Reads a question with fixed rules. A word it does not know makes it give up, because skipping
/// "except" or "more than" would give a confident wrong number.
struct RulesQuestionParser {
    static let longestQuestion = 200
    /// One for each language. A question is read in one language at a time.
    private let grammars: [RulesGrammar]

    init(context: QuestionContext) {
        grammars = RulesVocabulary.all.map { RulesGrammar(vocabulary: $0, context: context) }
    }

    /// Nil when the question is not understood in full, or needs a model to name a category.
    func parse(_ question: String) -> QueryProposal? {
        guard let reading = read(question), reading.topics == 0 else { return nil }
        return reading.proposal
    }

    /// A question understood in full, apart from everyday words that a model may turn into categories.
    func draft(_ question: String) -> QuestionDraft? {
        guard let reading = read(question), reading.topics > 0, let proposal = reading.proposal else { return nil }
        return QuestionDraft(proposal: proposal, topics: reading.topics)
    }

    /// Every way to read the whole question, of which there has to be exactly one. With two, a name of a shop
    /// or an account is also something else in this question, and picking one would be a guess.
    private func read(_ question: String) -> Reading? {
        guard question.count <= Self.longestQuestion else { return nil }
        let words = TextNormalizer.words(question)
        var complete: [Reading] = []
        for grammar in grammars {
            for reading in readings(of: words, with: grammar) where !complete.contains(reading) {
                complete.append(reading)
            }
        }
        return complete.count == 1 ? complete.first : nil
    }

    private func readings(of words: [String], with grammar: RulesGrammar) -> [Reading] {
        // The readings that end just before each word. A question has few words, and a reading at most one
        // shop and one account, so there are never many.
        var readings = [[Reading]](repeating: [], count: words.count + 1)
        readings[0] = [Reading()]
        for index in words.indices where !readings[index].isEmpty {
            for (size, meaning) in grammar.meanings(at: index, in: words) {
                for var reading in readings[index] where reading.take(meaning) {
                    if !readings[index + size].contains(reading) { readings[index + size].append(reading) }
                }
            }
        }
        return readings[words.count].filter { $0.proposal != nil }
    }

    /// What the words of one question add up to.
    private struct Reading: Equatable {
        private var categories: [String] = []
        private var periods: [SpendingPeriod] = []
        private var aggregates: [SpendingAggregate] = []
        private var merchants: [String] = []
        private var accounts: [String] = []
        private var asksForSpending = false
        private var asksWhatWasPaid = false
        private var asksWhatIsThere = false
        private(set) var topics = 0

        /// False when the question is one that cannot be answered.
        mutating func take(_ meaning: RulesGrammar.Meaning) -> Bool {
            switch meaning {
            case let .categories(names): categories += names.filter { !categories.contains($0) }
            case let .period(period): periods.append(period)
            case let .aggregate(aggregate): aggregates.append(aggregate)
            // Two shops or two accounts is a comparison, which this cannot do.
            case let .merchant(name):
                merchants.append(name)
                return merchants.count == 1
            case let .account(name):
                accounts.append(name)
                asksWhatIsThere = true
                return accounts.count == 1
            case .topic: topics += 1
            case let .spending(isPaid): (asksForSpending, asksWhatWasPaid) = (true, asksWhatWasPaid || isPaid)
            case .having: asksWhatIsThere = true
            case .unsupported: return false
            case .filler: break
            }
            return true
        }

        /// "How much" alone may be about a balance, so a word for spending or earning is needed, or a
        /// kind of answer about something named. "Wie viele Abos habe ich" is not about payments either.
        private var isAboutSpendingOrIncome: Bool {
            if categories.contains(Categories.income) { return true }
            guard !asksWhatIsThere else { return asksWhatWasPaid }
            return asksForSpending || (!aggregates.isEmpty && (!categories.isEmpty || !merchants.isEmpty))
        }

        /// Two periods or kinds of answer is a comparison too.
        var proposal: QueryProposal? {
            guard periods.count <= 1, aggregates.count <= 1, isAboutSpendingOrIncome else { return nil }
            return QueryProposal(
                categories: categories,
                period: periods.first ?? .thisMonth,
                aggregate: aggregates.first ?? .total,
                merchant: merchants.first,
                accountName: accounts.first,
                asksForSpending: asksForSpending
            )
        }
    }
}
