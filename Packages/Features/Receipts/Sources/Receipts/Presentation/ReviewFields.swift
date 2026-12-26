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
            Guess(field: "receipts.shop", certainty: viewModel.shownMerchant?.certainty)
            ForEach(others(viewModel.draft.reading.merchants, than: viewModel.merchant), id: \.self) { name in
                OtherGuess(field: "receipts.shop", title: name) { viewModel.merchant = name }
            }
        }
        Section {
            DSTextField(
                title: Text("receipts.total", bundle: .module), text: $viewModel.totalText, kind: .decimal,
                error: viewModel.totalIsWrong ? Text("receipts.total.wrong", bundle: .module) : nil
            )
            .accessibilityIdentifier("receipts.total")
            .id(ReviewView.Place.total)
            Guess(field: "receipts.total", certainty: viewModel.shownTotal?.certainty)
            ForEach(others(viewModel.draft.reading.totals, than: viewModel.shownTotal?.value), id: \.self) { total in
                OtherGuess(field: "receipts.total", title: viewModel.plain(total)) {
                    viewModel.totalText = viewModel.plain(total)
                }
            }
            Picker(selection: $viewModel.currency) {
                ForEach(Currency.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
            } label: {
                Text("receipts.currency", bundle: .module)
            }
            .accessibilityIdentifier("receipts.currency")
            Guess(field: "receipts.currency", certainty: viewModel.currencyCertainty)
        }
        Section {
            Toggle(isOn: hasDate) { Text("receipts.hasDate", bundle: .module) }
                .accessibilityIdentifier("receipts.hasDate")
            if viewModel.date != nil {
                DatePicker(selection: day, in: ...Date().addingTimeInterval(86400), displayedComponents: .date) {
                    Text("receipts.date", bundle: .module)
                }
                .environment(\.calendar, .receipts)
                Guess(field: "receipts.date", certainty: viewModel.shownDate?.certainty)
                ForEach(others(viewModel.draft.reading.dates, than: viewModel.date), id: \.self) { date in
                    OtherGuess(field: "receipts.date", title: date.receiptDay(locale)) { viewModel.date = date }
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
    /// Said before it: three rows that only say "Please check" are of no use.
    let field: String
    /// Nil when nothing was found or the person changed it.
    let certainty: Certainty?
    @Environment(\.locale) private var locale

    var body: some View {
        if let certainty {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.sm) {
                Image(systemName: certainty == .high ? "checkmark.seal" : "questionmark.circle")
                    .accessibilityHidden(true)
                Text(LocalizedStringKey(certainty.key), bundle: .module)
            }
            .font(DSFont.caption)
            .foregroundStyle(DSColor.textSecondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                Text(verbatim: "\(receiptText(field, locale)): \(receiptText(certainty.key, locale))")
            )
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
    /// Said before the value, because "4.25" alone means nothing.
    let field: String
    let title: String
    let action: () -> Void
    @Environment(\.locale) private var locale
    private var name: String { "\(receiptText(field, locale)): \(title)" }

    var body: some View {
        Button {
            action()
            // This row is gone now, and the field above it has changed.
            AccessibilityNotification.Announcement(name).post()
        } label: {
            AdaptiveRow {
                Text("receipts.alsoFound", bundle: .module).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
            } value: {
                Text(verbatim: title)
            }
        }
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityHint(Text("receipts.useThis", bundle: .module))
    }
}
