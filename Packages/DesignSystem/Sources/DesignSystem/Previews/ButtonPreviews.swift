import SwiftUI

private struct ButtonSamples: View {
    var body: some View {
        VStack(spacing: DSSpacing.md) {
            Button {} label: { Text("ds.preview.primary", bundle: .module) }
                .buttonStyle(.ds(.primary))
            Button {} label: { Text("ds.preview.secondary", bundle: .module) }
                .buttonStyle(.ds(.secondary))
            Button {} label: { Text("ds.preview.primary", bundle: .module) }
                .buttonStyle(.ds(.primary, isLoading: true))
            Button {} label: { Text("ds.preview.primary", bundle: .module) }
                .buttonStyle(.ds(.primary))
                .disabled(true)
        }
    }
}

#Preview("Buttons: EN light") { ButtonSamples().dsPreview(.englishLight) }
#Preview("Buttons: AR dark") { ButtonSamples().dsPreview(.arabicDark) }
#Preview("Buttons: AR light") { ButtonSamples().dsPreview(.arabicLight) }
#Preview("Buttons: EN large text") { ButtonSamples().dsPreview(.englishLargeText) }
