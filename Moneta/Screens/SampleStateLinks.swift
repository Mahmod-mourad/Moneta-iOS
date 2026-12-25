import DesignSystem
import SwiftUI

/// Buttons at the end of Settings that open the sample loading and error screens.
struct SampleStateLinks: View {
    let onShow: (Route) -> Void

    var body: some View {
        VStack(spacing: DSSpacing.md) {
            Button { onShow(.loadingSample) } label: { Text("home.showLoading") }
                .buttonStyle(.ds(.secondary))
            Button { onShow(.errorSample) } label: { Text("home.showError") }
                .buttonStyle(.ds(.secondary))
            #if DEBUG
            Button { onShow(.diagnostics) } label: { Text(verbatim: "Diagnostics") }
                .buttonStyle(.ds(.secondary))
                .accessibilityIdentifier("diagnostics.open")
            #endif
        }
    }
}
