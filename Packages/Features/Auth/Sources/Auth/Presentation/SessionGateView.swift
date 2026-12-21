import DesignSystem
import SwiftUI

/// Decides what the person sees: a spinner while the saved session is checked, the sign-in
/// screen when signed out, and the app itself when signed in.
struct SessionGateView<Content: View>: View {
    let session: SessionViewModel
    let login: LoginViewModel
    let content: () -> Content

    var body: some View {
        Group {
            switch session.state {
            case .restoring:
                restoring
            case let .signedOut(reason):
                LoginView(viewModel: login, showsSessionEnded: reason == .expired)
            case .signedIn:
                content()
            }
        }
        .task { await session.run() }
    }

    @ViewBuilder private var restoring: some View {
        if let failure = session.restoreFailure {
            ErrorStateView(
                title: Text("auth.restore.error.title", bundle: .module),
                message: AuthMessage(failure).text,
                onRetry: { Task { await session.restore() } }
            )
            .background(DSColor.background)
        } else {
            LoadingView(message: Text("auth.restoring", bundle: .module))
                .background(DSColor.background)
        }
    }
}
