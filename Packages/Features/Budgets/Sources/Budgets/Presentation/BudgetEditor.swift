import Core
import DesignSystem
import SwiftUI

/// Makes, changes or removes one budget, also without a connection.
struct BudgetEditor: View {
    @Bindable var viewModel: BudgetEditorViewModel
    /// Called after it is saved, before the sheet closes.
    let onSaved: () -> Void
    @State private var asksToRemove = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.budgetWords) private var words

    var body: some View {
        NavigationStack {
            Form {
                if viewModel.failed { BudgetSaveFailed() }
                if viewModel.isNew { categorySection }
                limitSection
                warningSection
                if !viewModel.isNew { removeSection }
            }
            .tint(DSColor.accent)
            .announces(problem, after: viewModel.failedAttempts)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("budgets.cancel", bundle: .module) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { finish(viewModel.save) } label: { Text("budgets.save", bundle: .module) }
                        .disabled(viewModel.isBusy)
                        .accessibilityIdentifier("budget.save")
                }
            }
        }
    }

    private var title: Text {
        viewModel.isNew
            ? Text("budgets.create", bundle: .module)
            : Text(verbatim: words.categoryName(viewModel.category, locale))
    }

    private var categorySection: some View {
        Picker(selection: $viewModel.category) {
            ForEach(viewModel.categories, id: \.self) { Text(verbatim: words.categoryName($0, locale)).tag($0) }
        } label: {
            Text("budgets.category", bundle: .module)
        } currentValueLabel: {
            // The system's own grey is under 4.5:1.
            Text(verbatim: words.categoryName(viewModel.category, locale)).foregroundStyle(DSColor.textSecondary)
        }
        // A menu cuts the chosen name at the largest text sizes.
        .pickerStyle(.navigationLink)
        .accessibilityIdentifier("budget.category")
    }

    private var limitSection: some View {
        Section {
            DSTextField(
                title: Text("budgets.limit", bundle: .module), text: $viewModel.limitText, kind: .decimal,
                error: viewModel.issue.map { Text(LocalizedStringKey($0.key), bundle: .module) }
            )
            .accessibilityIdentifier("budget.limit")
            Picker(selection: $viewModel.currency) {
                ForEach(Currency.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
            } label: {
                Text("budgets.currency", bundle: .module)
            }
        } footer: {
            footer("budgets.limit.footer")
        }
    }

    private var warningSection: some View {
        Section {
            Picker(selection: $viewModel.warnAt) {
                ForEach(warnings, id: \.self) { Text(verbatim: $0.formatted(.percent.locale(locale))).tag($0) }
            } label: {
                Text("budgets.warning", bundle: .module)
            }
            .accessibilityIdentifier("budget.warning")
        } footer: {
            footer("budgets.warning.footer")
        }
    }

    /// The system's own grey for a footer is under 4.5:1.
    private func footer(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module).foregroundStyle(DSColor.textSecondary)
    }

    private var removeSection: some View {
        Button(role: .destructive) { asksToRemove = true } label: {
            Text("budgets.remove", bundle: .module).foregroundStyle(DSColor.danger)
        }
            .disabled(viewModel.isBusy)
            .accessibilityIdentifier("budget.remove")
            .alert(Text("budgets.remove.question", bundle: .module), isPresented: $asksToRemove) {
                Button(role: .destructive) { finish(viewModel.remove) } label: {
                    Text("budgets.remove", bundle: .module)
                }
                Button(role: .cancel) {} label: { Text("budgets.cancel", bundle: .module) }
            } message: {
                Text("budgets.remove.message", bundle: .module)
            }
    }

    /// Also one from another phone that this app would not offer, or the picker would be empty.
    private var warnings: [Int] {
        Set(BudgetRules.warnings).union([viewModel.warnAt]).sorted()
    }

    private var problem: String? { viewModel.issue?.key ?? (viewModel.failed ? "budgets.saveFailed" : nil) }

    private func finish(_ work: @escaping () async -> Bool) {
        Task {
            guard await work() else { return }
            onSaved()
            dismiss()
        }
    }
}

private extension BudgetRules.LimitIssue {
    var key: String {
        switch self {
        case .missing: "budgets.limit.missing"
        case .invalid: "budgets.limit.invalid"
        case .tooLarge: "budgets.limit.tooLarge"
        }
    }
}

extension View {
    func budgetEditor(_ editor: Binding<BudgetEditorViewModel?>, onChange: @escaping () async -> Void) -> some View {
        dsSheet(isPresented: Binding(
            get: { editor.wrappedValue != nil }, set: { if !$0 { editor.wrappedValue = nil } }
        )) {
            if let viewModel = editor.wrappedValue {
                BudgetEditor(viewModel: viewModel) { Task { await onChange() } }
            }
        }
    }
}
