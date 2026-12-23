import DesignSystem
import SwiftUI

struct SuggestionCard: View {
    @State var viewModel: SuggestionViewModel

    var body: some View {
        VStack {
            if let suggestion = viewModel.suggestion { card(suggestion) }
        }
        .task { await viewModel.load() }
    }

    private func card(_ suggestion: CategorySuggestion) -> some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("insights.suggestion.title", bundle: .module).font(DSFont.caption)
                Text(InsightsStrings.categoryKey(suggestion.category), bundle: .module).font(DSFont.title)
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
                Button { viewModel.dismiss() } label: {
                    Text("insights.suggestion.reject", bundle: .module)
                }
                .buttonStyle(.ds(.secondary))
            }
        }
        .padding(DSSpacing.lg)
    }

    private func confidence(_ confidence: SuggestionConfidence) -> LocalizedStringKey {
        confidence == .high ? "insights.suggestion.high" : "insights.suggestion.medium"
    }
}
