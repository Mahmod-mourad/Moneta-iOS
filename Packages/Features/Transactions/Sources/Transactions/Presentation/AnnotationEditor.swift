import DesignSystem
import SwiftUI

/// Edits a copy and hands it over on Save, also without a connection.
struct AnnotationEditor: View {
    let transaction: Transaction
    let viewModel: AnnotationViewModel
    @State private var draft: Annotation
    /// Stays as it was, also when a sync changes the transaction while the editor is open.
    @State private var opened: Annotation
    @State private var newTag = ""
    @Environment(\.dismiss) private var dismiss

    init(transaction: Transaction, viewModel: AnnotationViewModel, noteToAdd: String? = nil) {
        self.transaction = transaction
        self.viewModel = viewModel
        _draft = State(initialValue: transaction.annotation.adding(note: noteToAdd))
        _opened = State(initialValue: transaction.annotation)
    }

    var body: some View {
        NavigationStack {
            Form {
                if viewModel.failed { SaveFailedText() }
                noteSection
                tagSection
                categorySection
            }
            .tint(DSColor.accent)
            .navigationTitle(Text("transactions.note.editTitle", bundle: .module))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("transactions.note.cancel", bundle: .module) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: { Text("transactions.note.save", bundle: .module) }
                        .disabled(viewModel.isBusy)
                        .accessibilityIdentifier("transaction.note.save")
                }
            }
        }
        .onAppear { viewModel.failed = false }
    }

    private var noteSection: some View {
        Section {
            TextField(text: $draft.note, axis: .vertical) { Text("transactions.note.note", bundle: .module) }
                .lineLimit(3...8)
                .accessibilityIdentifier("transaction.note.text")
        } header: {
            Text("transactions.note.note", bundle: .module).foregroundStyle(DSColor.textSecondary)
        } footer: {
            Text("transactions.note.limits", bundle: .module).foregroundStyle(DSColor.textSecondary)
        }
    }

    private var tagSection: some View {
        Section {
            ForEach(draft.tags, id: \.self) { tag in
                HStack {
                    Text(verbatim: tag)
                    Spacer()
                    Button { draft.tags.removeAll { $0 == tag } } label: {
                        Image(systemName: "minus.circle").frame(minWidth: DSTarget.minimum, minHeight: DSTarget.minimum)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("transactions.note.removeTag \(tag)", bundle: .module))
                }
            }
            if draft.tags.count < AnnotationRules.mostTags {
                HStack {
                    TextField(text: $newTag) { Text("transactions.note.newTag", bundle: .module) }
                        .onSubmit(addTag)
                        .accessibilityIdentifier("transaction.note.newTag")
                    Button(action: addTag) {
                        Image(systemName: "plus.circle").frame(minWidth: DSTarget.minimum, minHeight: DSTarget.minimum)
                    }
                    .buttonStyle(.borderless)
                    .disabled(AnnotationRules.cleanTag(newTag).isEmpty)
                    .accessibilityLabel(Text("transactions.note.addTag", bundle: .module))
                }
            }
        } header: {
            Text("transactions.note.tags", bundle: .module).foregroundStyle(DSColor.textSecondary)
        }
    }

    private var categorySection: some View {
        Section {
            Picker(selection: $draft.category) {
                Text("transactions.note.bankCategory \(CategoryStyle(transaction.bankCategory).title)", bundle: .module)
                    .tag(String?.none)
                ForEach(choices, id: \.self) { CategoryStyle($0).title.tag(String?.some($0)) }
            } label: {
                Text("transactions.detail.category", bundle: .module)
            }
            // A menu cuts the chosen name at the largest text sizes.
            .pickerStyle(.navigationLink)
        }
    }

    /// Also a chosen one that this version of the app does not know, or the picker would be empty.
    private var choices: [String] {
        guard let current = draft.category, !CategoryStyle.known.contains(current) else { return CategoryStyle.known }
        return CategoryStyle.known + [current]
    }

    private func addTag() {
        let tag = AnnotationRules.cleanTag(newTag)
        if !tag.isEmpty, !AnnotationRules.contains(draft.tags, tag) { draft.tags.append(tag) }
        newTag = ""
    }

    private func save() {
        // A tag that was typed but not added is meant to be there.
        addTag()
        Task { if await viewModel.save(draft, from: opened) { dismiss() } }
    }
}
