import DesignSystem
import SwiftUI

/// Week, month, quarter or year, and the one before or after.
struct PeriodPicker: View {
    @Bindable var viewModel: ReportsViewModel
    let text: ReportText
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: DSSpacing.sm) {
            // Four segments cut their words at the largest sizes.
            if typeSize.isAccessibilitySize { lengths.pickerStyle(.menu) } else { lengths.pickerStyle(.segmented) }
            HStack {
                step(-1, "chevron.backward", "reports.previous").accessibilityIdentifier("reports.previous")
                Text(verbatim: text.title(of: viewModel.period))
                    .font(DSFont.headline)
                    .foregroundStyle(DSColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("reports.period")
                step(1, "chevron.forward", "reports.next")
                    .disabled(!viewModel.canGoForward)
                    .accessibilityIdentifier("reports.next")
            }
        }
    }

    private var lengths: some View {
        Picker(selection: $viewModel.length) {
            ForEach(PeriodLength.allCases, id: \.self) { Text(verbatim: text("reports.length.\($0.rawValue)")).tag($0) }
        } label: {
            Text(verbatim: text("reports.length"))
        }
        .accessibilityIdentifier("reports.length")
    }

    private func step(_ count: Int, _ systemImage: String, _ key: String) -> some View {
        Button { viewModel.step(by: count) } label: {
            Label { Text(verbatim: text(key)) } icon: { Image(systemName: systemImage) }
                .labelStyle(.iconOnly)
                .frame(minWidth: DSTarget.minimum, minHeight: DSTarget.minimum)
                .contentShape(Rectangle())
        }
        .tint(DSColor.accent)
    }
}
