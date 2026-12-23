/// A model that can name a category. What it returns is untrusted.
protocol ModelCategorizer: Sendable {
    func category(for merchant: String) async throws -> String?
}

struct SuggestCategoryUseCase: Sendable {
    var model: (any ModelCategorizer)?

    func execute(merchant: String, current: String) async throws -> CategorySuggestion? {
        let text = String(merchant.prefix(80))
        var modelCategory: String?
        do {
            modelCategory = try await model?.category(for: text)
        } catch {
            try Task.checkCancellation()
        }
        return SuggestionPolicy.suggestion(
            current: current, keyword: KeywordCategorizer.category(for: text), model: modelCategory
        )
    }
}
