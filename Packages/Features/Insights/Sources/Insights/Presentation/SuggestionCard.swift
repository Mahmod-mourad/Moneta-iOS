import DesignSystem
import SwiftUI

struct SuggestionCard: View {
    @State var viewModel: SuggestionViewModel
    let category: String
    @Environment(\.locale) private var locale

    var body: some View {
        VStack {
            if let suggestion = viewModel.suggestion { card(suggestion) }
        }
        // Without a suggestion the row is empty, and VoiceOver would stop on it and say nothing.
        .accessibilityHidden(viewModel.suggestion == nil)
        .task { await viewModel.load() }
        .onChange(of: category) { _, category in viewModel.categoryChanged(to: category) }
        // The model can take seconds, so the person may already be past the row when the card appears.
        .onChange(of: viewModel.suggestion?.category) { _, category in
            guard let category else { return }
            announce("insights.suggestion.title", InsightsStrings.categoryName(category, locale: locale))
        }
        // On success the focused button disappears, and on failure the text is above it.
        .onChange(of: viewModel.accepted) { _, category in
            guard let category else { return }
            announce("insights.suggestion.accepted", InsightsStrings.categoryName(category, locale: locale))
        }
        .onChange(of: viewModel.failed) { _, failed in
            if failed { announce("insights.suggestion.failed") }
        }
    }

    private func announce(_ key: String, _ detail: String = "") {
        let text = InsightsStrings.string(key, locale: locale) + " " + detail
        AccessibilityNotification.Announcement(text).post()
    }

    private func card(_ suggestion: CategorySuggestion) -> some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("insights.suggestion.title", bundle: .module).font(DSFont.caption)
                    .accessibilityIdentifier("insights.suggestion.title")
                InsightsStrings.category(suggestion.category).font(DSFont.title)
                Text(confidence(suggestion.confidence), bundle: .module).font(DSFont.caption)
                if suggestion.usedModel {
                    Text("insights.suggestion.aiGenerated", bundle: .module).font(DSFont.caption)
                }
                if viewModel.failed {
                    Text("insights.suggestion.failed", bundle: .module).foregroundStyle(DSColor.danger)
                }
                Button { Task { await viewModel.accept() } } label: {
                    Text("insights.suggestion.accept", bundle: .module)
                }
                .buttonStyle(.ds(.primary))
                .accessibilityIdentifier("insights.suggestion.accept")
                Button {
                    viewModel.dismiss()
                    announce("insights.suggestion.dismissed")
                } label: {
                    Text("insights.suggestion.reject", bundle: .module)
                }
                .buttonStyle(.ds(.secondary))
            }
            .disabled(viewModel.isSaving)
        }
    }

    private func confidence(_ confidence: SuggestionConfidence) -> LocalizedStringKey {
        confidence == .high ? "insights.suggestion.high" : "insights.suggestion.medium"
    }
}
