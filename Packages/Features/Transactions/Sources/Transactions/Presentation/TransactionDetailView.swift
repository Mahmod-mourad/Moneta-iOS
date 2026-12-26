import Core
import DesignSystem
import Sync
import SwiftUI

struct TransactionDetailView<Accessory: View>: View {
    let transaction: Transaction
    let accountName: String?
    let syncStatus: SyncStatus
    let endedSyncs: Int
    let noteToAdd: String?
    let onNoteOffered: () -> Void
    @State var viewModel: AnnotationViewModel
    /// Scrolls with the details, so that large text can never push its buttons off the screen.
    @ViewBuilder let accessory: Accessory
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            AnnotationProblemSection(viewModel: viewModel)
            Section {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    Text(verbatim: transaction.merchant).font(DSFont.title)
                    AmountLabel(transaction.amount, as: .movement)
                }
                .accessibilityElement(children: .combine)
            }
            Section {
                line("transactions.detail.date", Text(transaction.bookedAt.formatted(
                    Date.FormatStyle(date: .long, time: .shortened).locale(locale)
                )))
                line("transactions.detail.category", CategoryStyle(transaction.category).title)
                line("transactions.detail.description", Text(verbatim: transaction.summary))
                if let accountName {
                    line("transactions.detail.account", Text(verbatim: accountName))
                }
                line("transactions.detail.reference", Text(verbatim: transaction.id))
            }
            AnnotationSection(
                transaction: transaction, viewModel: viewModel, noteToAdd: noteToAdd, onOffered: onNoteOffered
            )
            Section {
                accessory
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        // Also after every sync: the other version of a conflict can change while this row looks the same.
        .task(id: ProblemRequest(transaction: transaction, status: syncStatus, endedSyncs: endedSyncs)) {
            await viewModel.load()
        }
        .speaks(words("transactions.note.failed"), after: viewModel.failures)
        .speaks(words("transactions.conflict.changedAgain"), after: viewModel.newVersions)
    }

    private func words(_ key: String) -> String {
        Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
    }

    private func line(_ label: LocalizedStringKey, _ value: Text) -> some View {
        LabeledContent {
            // The system's own grey for a value is under 4.5:1 on white.
            value.font(DSFont.body).foregroundStyle(DSColor.textSecondary)
        } label: {
            Text(label, bundle: .module).font(DSFont.body)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ProblemRequest: Equatable {
    let transaction: Transaction
    let status: SyncStatus
    let endedSyncs: Int
}
