/// Answers on the device with fixed rules, with no model.
struct RulesInterpreter: QuestionInterpreter {
    func interpret(_ question: String, context: QuestionContext) async throws -> QueryProposal? {
        RulesQuestionParser(context: context).parse(question)
    }
}
