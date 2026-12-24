/// A question that code has read, except for some everyday words such as "flat" or "films".
struct QuestionDraft: Equatable, Sendable {
    let proposal: QueryProposal
    /// How many such words or phrases there are.
    let topics: Int

    /// Adds the categories a model named. Nil when it named none, dropped one that code had read, or
    /// did not name as many more as there are everyday words. With fewer, "films and medicine" could be
    /// answered with the total for medicine alone.
    func completed(with categories: [String]) -> QueryProposal? {
        let named = Set(categories)
        let known = Set(proposal.categories)
        guard !named.isEmpty, named.isSuperset(of: known), named.count == known.count + topics else { return nil }
        var completed = proposal
        completed.categories = categories
        return completed
    }
}
