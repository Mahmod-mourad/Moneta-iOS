import SwiftUI

/// A decimal field that hands over its value on every keystroke. A decimal pad has no return key,
/// so waiting for one would lose what was typed.
struct AmountField: View {
    let label: LocalizedStringKey
    @Binding var value: Decimal?
    @State private var text = ""
    @Environment(\.locale) private var locale

    var body: some View {
        LabeledContent {
            TextField(text: $text, prompt: Text(verbatim: "0")) { Text(label, bundle: .module) }
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        } label: {
            Text(label, bundle: .module)
        }
        .onAppear { text = value.map { $0.formatted(.number.locale(locale).grouping(.never)) } ?? "" }
        .onChange(of: text) { value = try? Decimal(text, format: .number.locale(locale)) }
        // "Clear" empties the value from outside.
        .onChange(of: value) {
            if value == nil, (try? Decimal(text, format: .number.locale(locale))) != nil { text = "" }
        }
    }
}
