import DesignSystem
import SwiftUI

/// Pushed from Settings to show the loading and error states full screen.
struct LoadingSampleScreen: View {
    var body: some View {
        LoadingView()
            .background(DSColor.background)
            .navigationTitle(Text("sample.loading.title"))
    }
}

struct ErrorSampleScreen: View {
    var body: some View {
        ErrorStateView(
            title: Text("sample.error.title"),
            message: Text("sample.error.message")
        ) {}
        .background(DSColor.background)
        .navigationTitle(Text("sample.error.title"))
    }
}
