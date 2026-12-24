enum SuggestionConfidence: Equatable, Sendable {
    /// The keywords and the model agree.
    case high
    /// Only one of them has an answer.
    case medium
}

struct CategorySuggestion: Equatable, Sendable {
    let category: String
    let confidence: SuggestionConfidence
    let usedModel: Bool
}

/// When a suggestion is worth showing. A model's own confidence is not used: it is not calibrated.
enum SuggestionPolicy {
    static func suggestion(current: String, keyword: String?, model: String?) -> CategorySuggestion? {
        if let keyword, let model, keyword != model { return nil }
        guard let category = keyword ?? model, Categories.all.contains(category), category != current else {
            return nil
        }
        // A transfer is left out of spending totals, so a shop's name must not be able to talk a model into it.
        if keyword == nil, category == Categories.transfer { return nil }
        let confidence: SuggestionConfidence = keyword != nil && model != nil ? .high : .medium
        // A row that already has a known category is only questioned when both agree.
        if Categories.all.contains(current), confidence != .high { return nil }
        return CategorySuggestion(category: category, confidence: confidence, usedModel: model != nil)
    }
}
