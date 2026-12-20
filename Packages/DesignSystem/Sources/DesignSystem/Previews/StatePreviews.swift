import SwiftUI

private struct StateSamples: View {
    var body: some View {
        VStack {
            LoadingView().frame(height: 120)
            EmptyStateView(
                systemImage: "tray",
                title: Text("ds.preview.empty.title", bundle: .module),
                message: Text("ds.preview.empty.message", bundle: .module),
                action: DSAction(title: Text("ds.preview.empty.action", bundle: .module)) {}
            )
            ErrorStateView(
                title: Text("ds.preview.error.title", bundle: .module),
                message: Text("ds.preview.error.message", bundle: .module)
            ) {}
        }
    }
}

#Preview("States: EN light") { StateSamples().dsPreview(.englishLight) }
#Preview("States: AR dark") { StateSamples().dsPreview(.arabicDark) }
#Preview("States: AR light") { StateSamples().dsPreview(.arabicLight) }
#Preview("States: EN large text") { StateSamples().dsPreview(.englishLargeText) }
