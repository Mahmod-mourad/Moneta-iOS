/// Decides whether a question the rules could not read may go to the model. A query cannot express
/// an exception, a comparison, a number or one shop or account, and a model may silently drop them.
/// The model also answers things that are not about money, so a money word is required.
enum ModelGate {
    private static let blockers: Set<String> = Set(TextNormalizer.words(
        "except without not no excluding besides but than over under above below between compare versus vs "
            + "more less balance account instead only if"
    ))

    private static let moneyWords: Set<String> = Set(TextNormalizer.words(
        "cost costs spend spent spending paid pay damage earn earned received take took taken came much"
    ))

    static func allows(_ question: String, context: QuestionContext) -> Bool {
        guard question.count <= RulesQuestionParser.longestQuestion else { return false }
        let words = TextNormalizer.words(question)
        guard words.contains(where: moneyWords.contains),
              !words.contains(where: { blockers.contains($0) || $0.contains(where: \.isNumber) }) else { return false }
        let names = context.merchants + context.accounts.map(\.name)
        return !names.contains { mentions(words, TextNormalizer.words($0)) }
    }

    private static func mentions(_ words: [String], _ name: [String]) -> Bool {
        guard !name.isEmpty, words.count >= name.count else { return false }
        return (0...(words.count - name.count)).contains { Array(words[$0..<$0 + name.count]) == name }
    }
}
