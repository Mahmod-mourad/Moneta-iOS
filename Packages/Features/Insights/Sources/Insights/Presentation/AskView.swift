import DesignSystem
import SwiftUI

struct AskView: View {
    @Bindable var viewModel: AskViewModel
    let summary: SummaryViewModel

    private static let examples: [String.LocalizationValue] = [
        "insights.example.food", "insights.example.rent", "insights.example.largest"
    ]

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("insights.ask.title", bundle: .module)
                    .font(DSFont.title)
                    .accessibilityAddTraits(.isHeader)
                DSTextField(title: Text("insights.ask.field", bundle: .module), text: $viewModel.question)
                    .onSubmit { viewModel.ask() }
                    .submitLabel(.search)
                Button { viewModel.ask() } label: { Text("insights.ask.button", bundle: .module) }
                    .buttonStyle(.ds(.primary))
                examples
                result
                SummaryCard(viewModel: summary)
            }
            .padding(DSSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var examples: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            ForEach(Self.examples.indices, id: \.self) { index in
                let text = InsightsStrings.string(Self.examples[index], locale: locale)
                Button {
                    viewModel.question = text
                    viewModel.ask()
                } label: {
                    Text(verbatim: text).font(DSFont.caption)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    @ViewBuilder private var result: some View {
        switch viewModel.state {
        case .idle: EmptyView()
        case .loading: ProgressView().frame(maxWidth: .infinity)
        case .failed: notice("insights.failed")
        case let .done(.unclear(status)):
            notice("insights.unclear")
            if let reason = InsightsStrings.statusKey(status) { notice(reason) }
        case .done(.incomplete): notice("insights.incomplete")
        case let .done(.answer(answer)): AnswerView(answer: answer)
        }
    }

    private func notice(_ key: LocalizedStringKey) -> some View {
        DSCard { Text(key, bundle: .module).font(DSFont.body) }
            .accessibilityIdentifier("insights.notice")
    }
}
