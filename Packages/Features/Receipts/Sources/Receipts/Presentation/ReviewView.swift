import Core
import DesignSystem
import SwiftUI

/// What was read, next to where it was read. Everything can be changed, and nothing is kept before Save.
struct ReviewView: View {
    @Bindable var viewModel: ReviewViewModel
    let hint: CategoryHint?
    let onSaved: () -> Void
    @State private var zoomed: CGImage?
    @Environment(\.locale) private var locale

    /// What went wrong may be several screens above the person.
    enum Place { case total, problem }

    var body: some View {
        ScrollViewReader { scroll in
            form.onChange(of: viewModel.failedAttempts) {
                say(viewModel.totalIsWrong ? "receipts.total.wrong" : "receipts.saveFailed", locale)
                // After the message has its place in the form.
                Task { scroll.scrollTo(viewModel.totalIsWrong ? Place.total : .problem, anchor: .center) }
            }
        }
    }

    private var form: some View {
        Form {
            Section {
                MarkedPicture(jpeg: viewModel.draft.jpeg, marks: viewModel.marks) { zoomed = $0 }
                    .listRowInsets(EdgeInsets())
            } footer: {
                note(viewModel.draft.reading.isEmpty ? "receipts.review.nothing" : "receipts.review.footer")
            }
            if viewModel.hasFailed { SaveProblem().id(Place.problem) }
            ReviewFields(viewModel: viewModel)
            MatchSection(viewModel: viewModel)
            if let hint, let chosen = viewModel.chosen, !viewModel.merchant.isEmpty {
                Section { hint(viewModel.merchant, chosen) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        .tint(DSColor.accent)
        // Not in the row of the picture: the list makes its rows again, and that closed it by itself.
        .dsCover(isPresented: Binding { zoomed != nil } set: { if !$0 { zoomed = nil } }) {
            if let zoomed { ZoomView(image: zoomed, boxes: viewModel.marks.map(\.box)) }
        }
        .scrollDismissesKeyboard(.interactively)
        // Typing asks once it stops for a moment.
        .task(id: viewModel.details) {
            guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
            await viewModel.findMatches()
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button { Task { if await viewModel.save() { onSaved() } } } label: {
                    Text("receipts.save", bundle: .module)
                }
                .disabled(viewModel.isSaving)
                .accessibilityIdentifier("receipts.save")
            }
        }
    }

    /// The system's own grey for a footer is under 4.5:1.
    private func note(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module).foregroundStyle(DSColor.textSecondary)
    }
}

private struct SaveProblem: View {
    var body: some View {
        Label { Text("receipts.saveFailed", bundle: .module) } icon: {
            Image(systemName: "exclamationmark.circle.fill")
        }
        .foregroundStyle(DSColor.danger)
    }
}

/// The transactions it may belong to, or the one it was opened from.
private struct MatchSection: View {
    @Bindable var viewModel: ReviewViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            if let fixed = viewModel.fixed {
                MatchRow(transaction: fixed)
            } else {
                ForEach(viewModel.matches) { match in
                    choice(match.transaction) { MatchRow(transaction: match.transaction) }
                }
                choice(nil) { Text("receipts.match.none", bundle: .module) }
            }
        } header: {
            // The system's own grey is under 4.5:1.
            Text("receipts.match.title", bundle: .module).foregroundStyle(DSColor.textSecondary)
        } footer: {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                if viewModel.hasOtherAmount { Text("receipts.match.otherAmount", bundle: .module) }
                if viewModel.matchesAreUnknown { Text("receipts.match.unknown", bundle: .module) }
                if viewModel.fixed == nil {
                    Text(viewModel.hasNoMatch ? "receipts.match.nothing" : "receipts.match.footer", bundle: .module)
                }
            }
            .foregroundStyle(DSColor.textSecondary)
        }
    }

    private func choice(_ transaction: ReceiptTransaction?, @ViewBuilder label: () -> some View) -> some View {
        let isChosen = viewModel.chosen == transaction
        return Button { viewModel.chosen = transaction } label: {
            HStack {
                label().frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(DSColor.accent)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(DSColor.textPrimary)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("receipts.match.\(transaction?.id ?? "none")")
    }
}

struct MatchRow: View {
    let transaction: ReceiptTransaction
    @Environment(\.locale) private var locale

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text(verbatim: transaction.merchant).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                Text(verbatim: transaction.bookedAt.receiptDay(locale))
                    .font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
            }
        } value: {
            AmountLabel(transaction.amount)
        }
    }
}

extension Date {
    func receiptDay(_ locale: Locale) -> String {
        formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: .receipts))
    }
}

extension Receipt {
    /// The day on the receipt. Without one, the day it was added, which must not look like it.
    func shownDay(_ locale: Locale) -> String {
        if let day = details.day { return day.date(in: .receipts).receiptDay(locale) }
        return String(format: receiptText("receipts.addedOn", locale), addedAt.receiptDay(locale))
    }
}
