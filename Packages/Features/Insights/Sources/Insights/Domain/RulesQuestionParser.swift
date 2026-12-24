import Foundation

/// Reads a question with fixed rules. A word it does not know makes it give up, because skipping
/// "except" or "more than" would give a confident wrong number.
struct RulesQuestionParser {
    private enum Meaning {
        case categories([String]), period(SpendingPeriod), aggregate(SpendingAggregate)
        case merchant(String), account(String), topic, spending, unsupported, filler
    }

    static let longestQuestion = 200
    private var phrases: [[String]: Meaning] = [:]
    private static let reserved = Set(words(in: RulesVocabulary.reserved).joined())
    private static let placeWords = Set(words(in: RulesVocabulary.placeWords).joined())
    private static let articles: Set<String> = ["the", "my"]

    init(context: QuestionContext) {
        add(RulesVocabulary.filler, .filler)
        add(RulesVocabulary.spending, .spending)
        add(RulesVocabulary.unsupported, .unsupported)
        add(RulesVocabulary.topics, .topic)
        for (name, words) in RulesVocabulary.categories { add(words.joined(separator: "|"), .categories([name])) }
        add(RulesVocabulary.food.joined(separator: "|"), .categories(["Dining", "Groceries"]))
        for (period, words) in RulesVocabulary.periods { add(words, .period(period)) }
        for (aggregate, words) in RulesVocabulary.aggregates { add(words, .aggregate(aggregate)) }
        let vocabulary = Set(phrases.keys.joined())
        for account in context.accounts { addName(account.name, .account(account.name), besides: vocabulary) }
        // Sorted, so that of two spellings of one shop the same one is shown every time.
        for merchant in context.merchants.sorted() { addName(merchant, .merchant(merchant), besides: vocabulary) }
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

    private func read(_ question: String) -> Reading? {
        guard question.count <= Self.longestQuestion, let found = meanings(of: question) else { return nil }
        var reading = Reading()
        for meaning in found where !reading.take(meaning) { return nil }
        return reading
    }

    /// What the words of one question add up to.
    private struct Reading {
        private var categories: [String] = []
        private var periods: [SpendingPeriod] = []
        private var aggregates: [SpendingAggregate] = []
        private var merchants: [String] = []
        private var accounts: [String] = []
        private var asksForSpending = false
        private(set) var topics = 0

        /// False when the question is one that cannot be answered.
        mutating func take(_ meaning: Meaning) -> Bool {
            switch meaning {
            case let .categories(names): categories += names
            case let .period(period): periods.append(period)
            case let .aggregate(aggregate): aggregates.append(aggregate)
            case let .merchant(name): merchants.append(name)
            case let .account(name): accounts.append(name)
            case .topic: topics += 1
            case .spending: asksForSpending = true
            case .unsupported: return false
            case .filler: break
            }
            return true
        }

        /// "How much" alone may be about a balance, so a word for spending or earning is needed, or a
        /// kind of answer about something named.
        private var isAboutSpendingOrIncome: Bool {
            asksForSpending || categories.contains(Categories.income)
                || (!aggregates.isEmpty && (!categories.isEmpty || !merchants.isEmpty))
        }

        /// Two periods, shops, accounts or kinds of answer is a comparison, which this cannot do.
        var proposal: QueryProposal? {
            guard merchants.count <= 1, accounts.count <= 1 else { return nil }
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

    /// The longest known phrase at each position. Nil at the first unknown word.
    private func meanings(of question: String) -> [Meaning]? {
        let words = TextNormalizer.words(question)
        let longest = phrases.keys.map(\.count).max() ?? 1
        var found: [Meaning] = []
        var index = 0
        while index < words.count {
            let sizes = stride(from: min(longest, words.count - index), to: 0, by: -1)
            let before = words[..<index]
            guard let size = sizes.first(where: { meaning(of: words[index..<index + $0], after: before) != nil }),
                  let meaning = meaning(of: words[index..<index + size], after: before) else { return nil }
            found.append(meaning)
            index += size
        }
        return found
    }

    /// A shop counts only after a place word, as in "at Carrefour". Anywhere else it may be a word of the
    /// question that a shop happens to be called.
    private func meaning(of words: ArraySlice<String>, after before: ArraySlice<String>) -> Meaning? {
        guard let meaning = phrases[Array(words)] else { return nil }
        guard case .merchant = meaning else { return meaning }
        let previous = before.last { !Self.articles.contains($0) }
        return previous.map(Self.placeWords.contains) == true ? meaning : nil
    }

    private static func words(in list: String) -> [[String]] {
        list.split(separator: "|").map { TextNormalizer.words(String($0)) }.filter { !$0.isEmpty }
    }

    private mutating func add(_ list: String, _ meaning: Meaning) {
        for words in Self.words(in: list) { phrases[words] = meaning }
    }

    /// A shop or account name is untrusted. It counts only if it has a word that is not in the vocabulary, not
    /// a number and not reserved, so it cannot change a question the rules read or stand for a word they refuse.
    private mutating func addName(_ name: String, _ meaning: Meaning, besides vocabulary: Set<String>) {
        let words = TextNormalizer.words(name)
        let isName = words.contains { word in
            !vocabulary.contains(word) && !Self.reserved.contains(word) && !word.allSatisfy(\.isNumber)
        }
        guard isName, phrases[words] == nil else { return }
        phrases[words] = meaning
    }
}
