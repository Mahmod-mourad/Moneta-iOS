import Foundation

/// Reads a question with fixed rules. A word it does not know makes it give up, because skipping
/// "except" or "more than" would give a confident wrong number.
struct RulesQuestionParser {
    private enum Meaning {
        case categories([String]), period(SpendingPeriod), aggregate(SpendingAggregate)
        case merchant(String), account(String), topic, spending, unsupported, filler

        func isSameKind(as other: Meaning) -> Bool {
            switch (self, other) {
            case (.merchant, .merchant), (.account, .account): true
            default: false
            }
        }
    }

    static let longestQuestion = 200
    private var phrases: [[String]: Meaning] = [:]
    /// What the names of shops and accounts can stand for: a shop, an account or both.
    private var names: [[String]: [Meaning]] = [:]
    private static let reserved = Set(words(in: RulesVocabulary.reserved).joined())
    private static let placeWords = Set(words(in: RulesVocabulary.placeWords).joined())
    private static let articles: Set<String> = [
        "the", "my", "der", "die", "das", "dem", "den", "meinem", "meinen", "meiner"
    ]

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

    /// Every way to read the whole question, of which there has to be exactly one. With two, a name of a shop
    /// or an account is also something else in this question, and picking one would be a guess.
    private func read(_ question: String) -> Reading? {
        guard question.count <= Self.longestQuestion else { return nil }
        let words = TextNormalizer.words(question)
        let longest = max(phrases.keys.map(\.count).max() ?? 1, names.keys.map(\.count).max() ?? 1)
        // The readings that end just before each word. A question has few words, and a reading at most one
        // shop and one account, so there are never many.
        var readings = [[Reading]](repeating: [], count: words.count + 1)
        readings[0] = [Reading()]
        for index in words.indices where !readings[index].isEmpty {
            for (size, meaning) in meanings(at: index, in: words, longest: longest) {
                for var reading in readings[index] where reading.take(meaning) {
                    if !readings[index + size].contains(reading) { readings[index + size].append(reading) }
                }
            }
        }
        let complete = readings[words.count].filter { $0.proposal != nil }
        return complete.count == 1 ? complete.first : nil
    }

    /// The longest phrase of the rules that starts here, and every name.
    private func meanings(at index: Int, in words: [String], longest: Int) -> [(size: Int, meaning: Meaning)] {
        var found: [(size: Int, meaning: Meaning)] = []
        var rule: (size: Int, meaning: Meaning)?
        // A name counts only after a place word, as in "at Carrefour" or "from my savings". Anywhere else it may
        // be a word of the question that a shop or an account happens to be called.
        let previous = words[..<index].last { !Self.articles.contains($0) }
        let isPlace = previous.map(Self.placeWords.contains) == true
        for size in 1...min(longest, words.count - index) {
            let phrase = Array(words[index..<index + size])
            if let meaning = phrases[phrase] { rule = (size, meaning) }
            if isPlace { found += names[phrase, default: []].map { (size, $0) } }
        }
        return found + (rule.map { [$0] } ?? [])
    }

    /// What the words of one question add up to.
    private struct Reading: Equatable {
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
            case let .categories(names): categories += names.filter { !categories.contains($0) }
            case let .period(period): periods.append(period)
            case let .aggregate(aggregate): aggregates.append(aggregate)
            // Two shops or two accounts is a comparison, which this cannot do.
            case let .merchant(name):
                merchants.append(name)
                return merchants.count == 1
            case let .account(name):
                accounts.append(name)
                return accounts.count == 1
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

    private static func words(in list: String) -> [[String]] {
        list.split(separator: "|").map { TextNormalizer.words(String($0)) }.filter { !$0.isEmpty }
    }

    private mutating func add(_ list: String, _ meaning: Meaning) {
        for words in Self.words(in: list) { phrases[words] = meaning }
    }

    /// The name of a shop or an account is untrusted. It may make a question be refused, but it cannot change
    /// how one is read: the reading without the name is always tried too, and two readings mean a refusal.
    ///
    /// A name with a reserved word or a period in it, or made only of numbers and words the rules know, is ignored.
    private mutating func addNames(_ list: [(name: String, meaning: Meaning)]) {
        let known = Set(phrases.keys.joined())
        let periods = Self.words(in: RulesVocabulary.periods.map(\.1).joined(separator: "|"))
        for (name, meaning) in list {
            let words = TextNormalizer.words(name)
            guard words.contains(where: { !known.contains($0) && !$0.allSatisfy(\.isNumber) }),
                  Self.reserved.isDisjoint(with: words), !periods.contains(where: { words.contains($0) }),
                  !names[words, default: []].contains(where: { $0.isSameKind(as: meaning) }) else { continue }
            names[words, default: []].append(meaning)
        }
    }
}
