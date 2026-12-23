import Observation

@MainActor
@Observable
final class SuggestionViewModel {
    private(set) var suggestion: CategorySuggestion?
    private(set) var failed = false
    private(set) var isSaving = false
    /// The category that was saved.
    private(set) var accepted: String?
    private var dismissed = false
    private let suggest: SuggestCategoryUseCase
    private let merchant: String
    private let current: String
    private let save: @MainActor (String) async throws -> Void

    init(
        suggest: SuggestCategoryUseCase, merchant: String, current: String,
        accept: @escaping @MainActor (String) async throws -> Void
    ) {
        self.suggest = suggest
        self.merchant = merchant
        self.current = current
        save = accept
    }

    func load() async {
        let found = try? await suggest.execute(merchant: merchant, current: current)
        if !dismissed { suggestion = found }
    }

    /// The only path that changes anything.
    func accept() async {
        guard let suggestion, !isSaving else { return }
        (isSaving, failed) = (true, false)
        defer { isSaving = false }
        do {
            try await save(suggestion.category)
            accepted = suggestion.category
            dismiss()
        } catch {
            failed = true
        }
    }

    func dismiss() {
        dismissed = true
        suggestion = nil
    }
}
