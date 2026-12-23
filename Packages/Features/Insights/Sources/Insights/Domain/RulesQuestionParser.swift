import Foundation

/// Reads a question with fixed rules. A word it does not know makes it give up, because skipping
/// "except" or "more than" would give a confident wrong number.
struct RulesQuestionParser {
    private enum Meaning {
        case categories([String]), period(SpendingPeriod), aggregate(SpendingAggregate)
        case merchant(String), account(String), intent, filler
    }

    static let longestQuestion = 200
    private var phrases: [[String]: Meaning] = [:]

    init(context: QuestionContext) {
        add(RulesVocabulary.filler, .filler)
        add(RulesVocabulary.intent, .intent)
        for (name, words) in RulesVocabulary.categories { add(words.joined(separator: "|"), .categories([name])) }
        add(RulesVocabulary.food.joined(separator: "|"), .categories(["Dining", "Groceries"]))
        for (period, words) in RulesVocabulary.periods { add(words, .period(period)) }
        for (aggregate, words) in RulesVocabulary.aggregates { add(words, .aggregate(aggregate)) }
        // Added last: a name in the person's own data wins over a general word.
        for account in context.accounts { add(account.name, .account(account.name)) }
        for merchant in context.merchants { add(merchant, .merchant(merchant)) }
    }

    func parse(_ question: String) -> QueryProposal? {
        guard question.count <= Self.longestQuestion, let found = meanings(of: question) else { return nil }
        var reading = Reading()
        for meaning in found where !reading.take(meaning) { return nil }
        return reading.proposal
    }

    /// What the words of one question add up to.
    private struct Reading {
        private var categories: [String] = []
        private var periods: [SpendingPeriod] = []
        private var aggregates: [SpendingAggregate] = []
        private var merchant: String?
        private var account: String?
        private var isAboutMoney = false

        /// False when the meaning cannot be combined with what was read before.
        mutating func take(_ meaning: Meaning) -> Bool {
            switch meaning {
            case let .categories(names): categories += names
            case let .period(period): periods.append(period)
            case let .aggregate(aggregate): aggregates.append(aggregate)
            case let .merchant(name):
                guard merchant == nil else { return false }
                merchant = name
            case let .account(name):
                guard account == nil else { return false }
                account = name
            case .intent: isAboutMoney = true
            case .filler: break
            }
            return true
        }

        /// Two periods or two kinds of answer is a comparison, which this cannot do.
        var proposal: QueryProposal? {
            guard periods.count <= 1, aggregates.count <= 1, isAboutMoney || !aggregates.isEmpty else { return nil }
            return QueryProposal(
                categories: categories,
                period: periods.first ?? .thisMonth,
                aggregate: aggregates.first ?? .total,
                merchant: merchant,
                accountName: account
            )
        }
    }

    /// The longest known phrase at each position. Nil at the first unknown word.
    private func meanings(of question: String) -> [Meaning]? {
        let words = TextNormalizer.words(question)
        let longest = phrases.keys.map(\.count).max() ?? 1
        var found: [Meaning] = []
        var index = 0
        while index < words.count {
            let sizes = stride(from: min(longest, words.count - index), to: 0, by: -1)
            guard let size = sizes.first(where: { phrases[Array(words[index..<index + $0])] != nil }),
                  let meaning = phrases[Array(words[index..<index + size])] else { return nil }
            found.append(meaning)
            index += size
        }
        return found
    }

    private mutating func add(_ list: String, _ meaning: Meaning) {
        for phrase in list.split(separator: "|") {
            let words = TextNormalizer.words(String(phrase))
            if !words.isEmpty { phrases[words] = meaning }
        }
    }
}
