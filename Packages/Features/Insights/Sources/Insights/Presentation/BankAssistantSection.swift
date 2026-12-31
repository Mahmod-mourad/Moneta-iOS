import DesignSystem
import SwiftUI

/// Offers a question that this phone could not read to the bank's assistant, and shows what it answers.
struct BankAssistantSection: View {
    let viewModel: BankAssistantViewModel
    let question: String
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            switch viewModel.state {
            case .idle: offer
            case let .asking(lookUp): asking(lookUp)
            case let .answered(answer): answered(answer)
            case let .failed(problem): failed(problem)
            }
        }
        .onChange(of: viewModel.state) { _, state in
            guard let text = BankAssistantStrings.announcement(state, locale: locale) else { return }
            AccessibilityNotification.Announcement(text).post()
        }
    }

    private var offer: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("insights.bank.title", bundle: .module)
                    .font(DSFont.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("insights.bank.offer", bundle: .module).font(DSFont.body)
                askButton(Text("insights.bank.ask", bundle: .module))
            }
        }
    }

    private func asking(_ lookUp: BankLookUp?) -> some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                HStack(spacing: DSSpacing.sm) {
                    ProgressView()
                    InsightsStrings.text(BankAssistantStrings.lookUpKey(lookUp)).font(DSFont.body)
                }
                .accessibilityElement(children: .combine)
                Button { viewModel.stop() } label: { Text("insights.bank.stop", bundle: .module) }
                    .buttonStyle(.ds(.secondary))
                    .accessibilityIdentifier("insights.bank.stop")
            }
        }
    }

    @ViewBuilder
    private func answered(_ answer: BankAnswer) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            Text(verbatim: BankAssistantStrings.words(answer, locale: locale))
                .font(DSFont.body)
                .textSelection(.enabled)
                .accessibilityIdentifier("insights.bank.words")
            if answer.text != nil { caption("insights.bank.note") }
        }
        ForEach(answer.figures.indices, id: \.self) { BankFiguresView(figures: answer.figures[$0]) }
        if answer.hasUnreadable { caption("insights.bank.unreadable") }
    }

    private func failed(_ problem: BankProblem) -> some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                InsightsStrings.text(BankAssistantStrings.problemKey(problem))
                    .font(DSFont.body)
                    .accessibilityIdentifier("insights.bank.problem")
                if problem != .notOffered { askButton(Text("insights.bank.again", bundle: .module)) }
            }
        }
    }

    private func askButton(_ title: Text) -> some View {
        Button { viewModel.ask(question) } label: { title }
            .buttonStyle(.ds(.secondary))
            .accessibilityIdentifier("insights.bank.ask")
    }

    private func caption(_ key: String) -> some View {
        InsightsStrings.text(key).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
    }
}
