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
    private let onEvent: @MainActor (InsightsEvent) -> Void

    init(
        suggest: SuggestCategoryUseCase, merchant: String, current: String,
        accept: @escaping @MainActor (String) async throws -> Void,
        onEvent: @escaping @MainActor (InsightsEvent) -> Void = { _ in }
    ) {
        self.onEvent = onEvent
        self.suggest = suggest
        self.merchant = merchant
        self.current = current
        save = accept
    }

    /// Called again when the card comes back into view. What is shown stays, so it cannot change under a finger.
    func load() async {
        guard suggestion == nil, !dismissed else { return }
        let found = try? await suggest.execute(merchant: merchant, current: current)
        if !dismissed, suggestion == nil { suggestion = found }
    }

    /// The only path that changes anything.
    func accept() async {
        guard let suggestion, !isSaving else { return }
        (isSaving, failed) = (true, false)
        defer { isSaving = false }
        do {
            try await save(suggestion.category)
            accepted = suggestion.category
            close()
            onEvent(.suggestionAccepted)
        } catch {
            failed = true
        }
    }

    /// The person chose a category somewhere else, or it came from another phone. The offer is out of date then.
    func categoryChanged(to category: String) {
        guard category != current, !isSaving else { return }
        close()
    }

    func dismiss() {
        close()
        onEvent(.suggestionDismissed)
    }

    private func close() {
        dismissed = true
        suggestion = nil
    }
}
