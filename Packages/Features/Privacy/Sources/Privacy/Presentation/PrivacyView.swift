import DesignSystem
import SwiftUI

/// What is kept and sent, the export, and at the end whatever the app adds, which is deleting the account.
struct PrivacyView<Deletion: View>: View {
    let viewModel: ExportViewModel
    let deletion: Deletion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                SummarySection()
                ExportSection(viewModel: viewModel)
                deletion
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
        .navigationTitle(Text("privacy.title", bundle: .module))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { viewModel.discard() }
    }
}

private struct SummarySection: View {
    private static let facts: [(icon: String, key: String)] = [
        ("iphone", "privacy.summary.phone"), ("building.columns", "privacy.summary.server"),
        ("chart.bar", "privacy.summary.counts"), ("sparkles", "privacy.summary.model"),
        ("hand.raised", "privacy.summary.none")
    ]

    /// One width for every icon, so that the texts start on one line.
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 28
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            SectionTitle(key: "privacy.summary.title")
            DSCard {
                VStack(alignment: .leading, spacing: DSSpacing.md) {
                    ForEach(Self.facts, id: \.key) { fact in
                        Label {
                            Text(LocalizedStringKey(fact.key), bundle: .module)
                                .font(DSFont.body)
                                .foregroundStyle(DSColor.textPrimary)
                        } icon: {
                            // Only decoration, and at the largest sizes the words need its room.
                            if !textSize.isAccessibilitySize {
                                Image(systemName: fact.icon).foregroundStyle(DSColor.accent).frame(width: iconWidth)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct ExportSection: View {
    let viewModel: ExportViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            SectionTitle(key: "privacy.export.title")
            Text("privacy.export.message", bundle: .module)
                .font(DSFont.body)
                .foregroundStyle(DSColor.textSecondary)
            content
        }
        .onChange(of: viewModel.state) { _, state in announce(state) }
    }

    @ViewBuilder private var content: some View {
        if case let .ready(result) = viewModel.state {
            if !result.isComplete { notice("privacy.export.incomplete") }
            if result.isStale { notice("privacy.export.stale") }
            share(result.pdf, "privacy.export.sharePDF", "doc.richtext", "privacy.share.pdf")
            share(result.json, "privacy.export.shareJSON", "curlybraces", "privacy.share.json")
        } else {
            if viewModel.state == .failed { notice("privacy.export.failed") }
            Button { Task { await viewModel.export(locale: locale) } } label: {
                Text("privacy.export.start", bundle: .module)
            }
            .buttonStyle(.ds(.primary, isLoading: viewModel.state == .preparing))
            .disabled(viewModel.state == .preparing)
            .accessibilityIdentifier("privacy.export")
        }
    }

    private func share(_ file: URL, _ key: LocalizedStringKey, _ icon: String, _ identifier: String) -> some View {
        ShareLink(item: file) {
            Label { Text(key, bundle: .module) } icon: { Image(systemName: icon) }
        }
        .buttonStyle(.ds(.secondary))
        .accessibilityIdentifier(identifier)
    }

    private func notice(_ key: LocalizedStringKey) -> some View {
        Label { Text(key, bundle: .module) } icon: { Image(systemName: "exclamationmark.circle.fill") }
            .font(DSFont.body)
            .foregroundStyle(DSColor.danger)
    }

    private func announce(_ state: ExportViewModel.State) {
        guard let text = PrivacyStrings.announcement(state, locale: locale) else { return }
        AccessibilityNotification.Announcement(text).post()
    }
}

private struct SectionTitle: View {
    let key: LocalizedStringKey

    var body: some View {
        Text(key, bundle: .module)
            .font(DSFont.headline)
            .foregroundStyle(DSColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}
