import DesignSystem
import SwiftUI

/// The person's note and tags, and the way to change them.
struct AnnotationSection: View {
    let transaction: Transaction
    let viewModel: AnnotationViewModel
    let noteToAdd: String?
    /// Remembered outside, because this view is built again after the app lock.
    let onOffered: () -> Void
    @State private var isEditing = false
    @State private var hasOffered = false

    var body: some View {
        Section {
            AnnotationText(annotation: transaction.annotation, emptyNote: "transactions.note.none")
            SyncMarker(state: transaction.syncState, saysSynced: transaction.annotation != Annotation())
            Button {
                hasOffered = true
                isEditing = true
            } label: {
                Text("transactions.note.edit", bundle: .module).font(DSFont.body)
            }
            .tint(DSColor.accent)
            .accessibilityIdentifier("transaction.note.edit")
            // On the button: on the section, the list would attach one sheet to every row in it.
            .dsSheet(isPresented: $isEditing) {
                AnnotationEditor(
                    transaction: transaction, viewModel: viewModel, noteToAdd: hasOffered ? nil : noteToAdd
                )
            }
            .onAppear { if noteToAdd != nil, !hasOffered { isEditing = true } }
            // Once. After that the button opens the note as it is.
            .onChange(of: isEditing) { _, isOpen in
                guard !isOpen else { return }
                hasOffered = true
                if noteToAdd != nil { onOffered() }
            }
        } header: {
            // The system's own grey is under 4.5:1.
            Text("transactions.note.title", bundle: .module).foregroundStyle(DSColor.textSecondary)
        }
    }
}

struct AnnotationText: View {
    let annotation: Annotation
    let emptyNote: LocalizedStringKey
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            if !annotation.note.isEmpty {
                Text(verbatim: annotation.note).font(DSFont.body)
            } else if annotation.tags.isEmpty {
                Text(emptyNote, bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textSecondary)
            }
            if !annotation.tags.isEmpty {
                LabeledContent {
                    Text(verbatim: annotation.tags.formatted(.list(type: .and, width: .narrow).locale(locale)))
                        .foregroundStyle(DSColor.textSecondary)
                } label: {
                    Text("transactions.note.tags", bundle: .module)
                }
                .font(DSFont.body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Only there when the person has to decide something.
struct AnnotationProblemSection: View {
    let viewModel: AnnotationViewModel

    var body: some View {
        switch viewModel.problem?.kind {
        case nil: EmptyView()
        case let .conflict(mine, theirs):
            Section {
                explanation("transactions.conflict.title", viewModel.changedAgain
                    ? "transactions.conflict.changedAgain" : "transactions.conflict.message")
                version("transactions.conflict.mine", mine)
                version("transactions.conflict.theirs", theirs)
                choice("transactions.conflict.keepMine", .mine)
                choice("transactions.conflict.keepTheirs", .theirs)
                failure
            }
        case .refused:
            Section {
                explanation("transactions.refused.title", "transactions.refused.message")
                choice("transactions.refused.retry", .mine)
                choice("transactions.refused.drop", .theirs)
                failure
            }
        }
    }

    @ViewBuilder private var failure: some View {
        if viewModel.failed { SaveFailedText() }
    }

    private func explanation(_ title: LocalizedStringKey, _ message: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text(title, bundle: .module).font(DSFont.headline)
            Text(message, bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func version(_ title: LocalizedStringKey, _ annotation: Annotation) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text(title, bundle: .module).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
            AnnotationText(annotation: annotation, emptyNote: "transactions.conflict.noNote")
        }
        .accessibilityElement(children: .combine)
    }

    private func choice(_ title: LocalizedStringKey, _ choice: AnnotationChoice) -> some View {
        Button { Task { await viewModel.decide(choice) } } label: {
            Text(title, bundle: .module).font(DSFont.body)
        }
        .tint(DSColor.accent)
        .disabled(viewModel.isBusy)
    }
}

struct SaveFailedText: View {
    var body: some View {
        Text("transactions.note.failed", bundle: .module).font(DSFont.body).foregroundStyle(DSColor.danger)
    }
}
