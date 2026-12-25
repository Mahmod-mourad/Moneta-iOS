import Foundation

/// The phrases of one language, with the names of this person's shops and accounts.
struct RulesGrammar {
    enum Meaning {
        case categories([String]), period(SpendingPeriod), aggregate(SpendingAggregate)
        case merchant(String), account(String), topic, spending(isPaid: Bool), having, unsupported, filler

        func isSameKind(as other: Meaning) -> Bool {
            switch (self, other) {
            case (.merchant, .merchant), (.account, .account): true
            default: false
            }
        }

        var isAccount: Bool { if case .account = self { true } else { false } }
    }

    private var phrases: [[String]: Meaning] = [:]
    /// What the names of shops and accounts can stand for: a shop, an account or both.
    private var names: [[String]: [Meaning]] = [:]
    private let placeWords: Set<String>
    private let articles: Set<String>
    private let targetWords: Set<String>
    private var longest = 1
    private static let reserved = Set(words(in: RulesVocabulary.reserved).joined())
    /// Of every language: a shop called "Januar" is a month in an English question too.
    private static let periods = RulesVocabulary.all.flatMap(\.periods).flatMap { words(in: $0.1) }

    init(vocabulary: RulesVocabulary, context: QuestionContext) {
        placeWords = Set(Self.words(in: vocabulary.placeWords).joined())
        targetWords = Set(Self.words(in: vocabulary.targetWords).joined())
        articles = Set(Self.words(in: vocabulary.articles).joined())
        add(vocabulary.filler, .filler)
        add(vocabulary.spending, .spending(isPaid: false))
        add(vocabulary.paid, .spending(isPaid: true))
        add(vocabulary.having, .having)
        add(vocabulary.unsupported, .unsupported)
        add(vocabulary.topics, .topic)
        for (name, words) in vocabulary.categories { add(words, .categories([name])) }
        add(vocabulary.food, .categories(["Dining", "Groceries"]))
        for (period, words) in vocabulary.periods { add(words, .period(period)) }
        for (aggregate, words) in vocabulary.aggregates { add(words, .aggregate(aggregate)) }
        // Sorted, so that of two spellings of one shop the same one is shown every time.
        addNames(
            context.accounts.map { ($0.name, .account($0.name)) }
                + context.merchants.sorted().map { ($0, .merchant($0)) }
        )
        longest = max(phrases.keys.map(\.count).max() ?? 1, names.keys.map(\.count).max() ?? 1)
    }

    /// The longest phrase of the rules that starts here, and every name.
    func meanings(at index: Int, in words: [String]) -> [(size: Int, meaning: Meaning)] {
        var found: [(size: Int, meaning: Meaning)] = []
        var rule: (size: Int, meaning: Meaning)?
        // A name counts only after a place word, as in "at Carrefour" or "from my savings". Anywhere else it may
        // be a word of the question that a shop or an account happens to be called.
        let previous = words[..<index].last { !articles.contains($0) }
        let isPlace = previous.map(placeWords.contains) == true
        let isTarget = previous.map(targetWords.contains) == true
        for size in 1...min(longest, words.count - index) {
            let phrase = Array(words[index..<index + size])
            if let meaning = phrases[phrase] { rule = (size, meaning) }
            guard isPlace else { continue }
            found += names[phrase, default: []].filter { !isTarget || !$0.isAccount }.map { (size, $0) }
        }
        return found + (rule.map { [$0] } ?? [])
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
        for (name, meaning) in list {
            let words = TextNormalizer.words(name)
            guard words.contains(where: { !known.contains($0) && !$0.allSatisfy(\.isNumber) }),
                  Self.reserved.isDisjoint(with: words), !Self.periods.contains(where: { words.contains($0) }),
                  !names[words, default: []].contains(where: { $0.isSameKind(as: meaning) }) else { continue }
            names[words, default: []].append(meaning)
        }
    }
}
