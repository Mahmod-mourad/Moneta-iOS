import Core
import DesignSystem
import SwiftUI

/// The shop, the total and the date, each with how sure the reading is and what else it may be.
struct ReviewFields: View {
    @Bindable var viewModel: ReviewViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            DSTextField(title: Text("receipts.shop", bundle: .module), text: $viewModel.merchant)
                .accessibilityIdentifier("receipts.shop")
            Guess(certainty: viewModel.shownMerchant?.certainty)
            ForEach(others(viewModel.draft.reading.merchants, than: viewModel.merchant), id: \.self) { name in
                OtherGuess(title: name) { viewModel.merchant = name }
            }
        }
        Section {
            DSTextField(
                title: Text("receipts.total", bundle: .module), text: $viewModel.totalText, kind: .decimal,
                error: viewModel.totalIsWrong ? Text("receipts.total.wrong", bundle: .module) : nil
            )
            .accessibilityIdentifier("receipts.total")
            Guess(certainty: viewModel.shownTotal?.certainty)
            ForEach(others(viewModel.draft.reading.totals, than: viewModel.shownTotal?.value), id: \.self) { total in
                OtherGuess(title: viewModel.plain(total)) { viewModel.totalText = viewModel.plain(total) }
            }
            Picker(selection: $viewModel.currency) {
                ForEach(Currency.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
            } label: {
                Text("receipts.currency", bundle: .module)
            }
            .accessibilityIdentifier("receipts.currency")
            Guess(certainty: viewModel.shownCurrency?.certainty)
        }
        Section {
            Toggle(isOn: hasDate) { Text("receipts.hasDate", bundle: .module) }
                .accessibilityIdentifier("receipts.hasDate")
            if viewModel.date != nil {
                DatePicker(selection: day, in: ...Date().addingTimeInterval(86400), displayedComponents: .date) {
                    Text("receipts.date", bundle: .module)
                }
                .environment(\.calendar, .receipts)
                Guess(certainty: viewModel.shownDate?.certainty)
                ForEach(others(viewModel.draft.reading.dates, than: viewModel.date), id: \.self) { date in
                    OtherGuess(title: date.receiptDay(locale)) { viewModel.date = date }
                }
            }
        }
    }

    private var hasDate: Binding<Bool> {
        Binding(get: { viewModel.date != nil }, set: { isOn in
            viewModel.date = isOn ? viewModel.draft.reading.dates.first?.value ?? Date() : nil
        })
    }

    private var day: Binding<Date> {
        Binding(get: { viewModel.date ?? Date() }, set: { viewModel.date = $0 })
    }

    private func others<Value>(_ candidates: [Candidate<Value>], than shown: Value?) -> [Value] {
        candidates.map(\.value).filter { $0 != shown }
    }
}

/// In words and with a symbol, never by colour alone.
private struct Guess: View {
    /// Nil when nothing was found or the person changed it.
    let certainty: Certainty?

    var body: some View {
        if let certainty {
            Label {
                Text(LocalizedStringKey(certainty.key), bundle: .module)
            } icon: {
                Image(systemName: certainty == .high ? "checkmark.seal" : "questionmark.circle")
            }
            .font(DSFont.caption)
            .foregroundStyle(DSColor.textSecondary)
        }
    }
}

private extension Certainty {
    var key: String {
        switch self {
        case .high: "receipts.sure"
        case .medium: "receipts.check"
        case .low: "receipts.unsure"
        }
    }
}

private struct OtherGuess: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { Text(verbatim: title) } icon: { Image(systemName: "arrow.uturn.up") }
        }
        .accessibilityHint(Text("receipts.useThis", bundle: .module))
    }
}
