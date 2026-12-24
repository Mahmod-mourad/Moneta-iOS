import DesignSystem
import SwiftUI

struct AskView: View {
    @Bindable var viewModel: AskViewModel
    let summary: SummaryViewModel

    private static let examples = [
        "insights.example.food", "insights.example.rent", "insights.example.largest"
    ]

    @Environment(\.locale) private var locale
    @FocusState private var isTyping: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("insights.ask.title", bundle: .module)
                    .font(DSFont.title)
                    .accessibilityAddTraits(.isHeader)
                DSTextField(title: Text("insights.ask.field", bundle: .module), text: $viewModel.question)
                    .focused($isTyping)
                    .onSubmit { ask() }
                    .submitLabel(.search)
                Button { ask() } label: { Text("insights.ask.button", bundle: .module) }
                    .buttonStyle(.ds(.primary))
                    .disabled(!viewModel.canAsk)
                    .accessibilityIdentifier("insights.ask")
                examples
                result
                SummaryCard(viewModel: summary)
            }
            .padding(DSSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(DSColor.background)
        // The result appears below the examples, so VoiceOver has to say it.
        .onChange(of: viewModel.state) { _, state in
            guard let text = InsightsStrings.announcement(state, locale: locale) else { return }
            AccessibilityNotification.Announcement(text).post()
        }
    }

    /// Closes the keyboard, which would cover the answer.
    private func ask() {
        isTyping = false
        viewModel.ask()
    }

    private var examples: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            ForEach(Self.examples.indices, id: \.self) { index in
                let text = InsightsStrings.string(Self.examples[index], locale: locale)
                Button {
                    viewModel.question = text
                    ask()
                } label: {
                    Text(verbatim: text).font(DSFont.caption).frame(minHeight: DSTarget.minimum)
                }
                .buttonStyle(.bordered)
                .tint(DSColor.accent)
            }
        }
    }

    @ViewBuilder private var result: some View {
        switch viewModel.state {
        case .idle: EmptyView()
        case .loading: LoadingView(message: Text("insights.loading", bundle: .module))
        case .failed: notice("insights.failed")
        case let .done(.unclear(status)):
            // After a time-out nobody knows whether the question was clear.
            if status != .tookTooLong { notice("insights.unclear") }
            if let reason = InsightsStrings.statusKey(status) { notice(reason) }
        case .done(.incomplete): notice("insights.incomplete")
        case let .done(.answer(answer)): AnswerView(answer: answer)
        }
    }

    private func notice(_ key: String) -> some View {
        DSCard { InsightsStrings.text(key).font(DSFont.body) }
            .accessibilityIdentifier("insights.notice")
    }
}
