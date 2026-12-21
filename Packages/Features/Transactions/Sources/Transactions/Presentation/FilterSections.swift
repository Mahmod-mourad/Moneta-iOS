import SwiftUI

struct DateRangeSection: View {
    @Binding var from: Date?
    @Binding var through: Date?

    var body: some View {
        Section {
            optionalDate("transactions.filter.from", date: $from)
            optionalDate("transactions.filter.through", date: $through)
        } header: {
            Text("transactions.filter.dates", bundle: .module)
        }
    }

    @ViewBuilder
    private func optionalDate(_ label: LocalizedStringKey, date: Binding<Date?>) -> some View {
        Toggle(isOn: Binding(
            get: { date.wrappedValue != nil },
            set: { date.wrappedValue = $0 ? .now : nil }
        )) {
            Text(label, bundle: .module)
        }
        if let value = date.wrappedValue {
            DatePicker(
                selection: Binding(get: { value }, set: { date.wrappedValue = $0 }),
                displayedComponents: .date
            ) {
                Text(label, bundle: .module)
            }
            .labelsHidden()
        }
    }
}

struct CategorySection: View {
    @Binding var selection: Set<String>

    var body: some View {
        Section {
            ForEach(CategoryStyle.known, id: \.self) { category in
                let chosen = selection.contains(category)
                Button {
                    selection.formSymmetricDifference([category])
                } label: {
                    HStack {
                        CategoryStyle(category).title
                        Spacer()
                        if chosen { Image(systemName: "checkmark").accessibilityHidden(true) }
                    }
                }
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        } header: {
            Text("transactions.detail.category", bundle: .module)
        }
    }
}
