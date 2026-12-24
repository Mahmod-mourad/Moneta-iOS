import Foundation

/// Reads a question with fixed rules. A word it does not know makes it give up, because skipping
/// "except" or "more than" would give a confident wrong number.
struct RulesQuestionParser {
    private enum Meaning {
        case categories([String]), period(SpendingPeriod), aggregate(SpendingAggregate)
        case merchant(String), account(String), unclearName, topic, spending, unsupported, filler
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
        // Sorted, so that of two spellings of one shop the same one is shown every time.
        addNames(
            context.accounts.map { ($0.name, .account($0.name)) }
                + context.merchants.sorted().map { ($0, .merchant($0)) }
        )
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
            case .unsupported, .unclearName: return false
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

    /// A name counts only after a place word, as in "at Carrefour" or "from my savings". Anywhere else it may
    /// be a word of the question that a shop or an account happens to be called.
    private func meaning(of words: ArraySlice<String>, after before: ArraySlice<String>) -> Meaning? {
        guard let meaning = phrases[Array(words)] else { return nil }
        switch meaning {
        case .merchant, .account, .unclearName: break
        default: return meaning
        }
        let previous = before.last { !Self.articles.contains($0) }
        return previous.map(Self.placeWords.contains) == true ? meaning : nil
    }

    private static func words(in list: String) -> [[String]] {
        list.split(separator: "|").map { TextNormalizer.words(String($0)) }.filter { !$0.isEmpty }
    }

    private mutating func add(_ list: String, _ meaning: Meaning) {
        for words in Self.words(in: list) { phrases[words] = meaning }
    }

    /// The name of a shop or an account is untrusted, so it may make a question be refused but must not change
    /// the figure of one that the rules can read (ADR 020):
    /// - made only of words the rules know, reserved words and numbers: ignored;
    /// - with a reserved word or a period in it, or readable in another way as well: the question is refused.
    private mutating func addNames(_ names: [(name: String, meaning: Meaning)]) {
        let known = Set(phrases.keys.joined())
        let periods = Self.words(in: RulesVocabulary.periods.map(\.1).joined(separator: "|"))
        let all = Set(names.map { TextNormalizer.words($0.name) }).filter { words in
            words.contains { !known.contains($0) && !Self.reserved.contains($0) && !$0.allSatisfy(\.isNumber) }
        }
        var found: [[String]: Meaning] = [:]
        for (name, meaning) in names {
            let words = TextNormalizer.words(name)
            guard all.contains(words), found[words] == nil else { continue }
            let isUnclear = !Self.reserved.isDisjoint(with: words) || periods.contains { words.contains($0) }
                || Self.isMade(of: known, and: all, words)
            found[words] = isUnclear ? .unclearName : meaning
        }
        phrases.merge(found) { rule, _ in rule }
    }

    /// Whether the words can also be read as other names and words the rules know, one after the other.
    private static func isMade(of known: Set<String>, and names: Set<[String]>, _ words: [String]) -> Bool {
        // The positions that such a reading can reach from the first word.
        var reached: Set<Int> = [words.startIndex]
        for index in words.indices where reached.contains(index) {
            if known.contains(words[index]) { reached.insert(index + 1) }
            for end in index + 1...words.count where end - index < words.count {
                if names.contains(Array(words[index..<end])) { reached.insert(end) }
            }
        }
        return reached.contains(words.endIndex)
    }
}
