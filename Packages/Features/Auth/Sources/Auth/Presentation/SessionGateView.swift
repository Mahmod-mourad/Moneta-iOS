import DesignSystem
import SwiftUI

/// Decides what the person sees: a spinner while the saved session is checked, the sign-in
/// screen when signed out, the lock screen when the app is locked, and otherwise the app itself.
struct SessionGateView<Content: View>: View {
    let session: SessionViewModel
    let login: LoginViewModel
    let lock: AppLockViewModel
    let account: AccountSectionViewModel
    let content: (SessionUser) -> Content
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch session.state {
            case .restoring:
                restoring
            case let .signedOut(reason):
                LoginView(viewModel: login, showsSessionEnded: reason == .expired)
            case let .signedIn(profile):
                if lock.isLocked {
                    LockView(viewModel: lock, account: account)
                } else {
                    content(SessionUser(id: profile.id))
                }
            }
        }
        .environment(\.staysCoveredOnReturn, lock.mayLockOnReturn)
        .overlay { if lock.isCovered { PrivacyCover() } }
        .task { await session.run() }
        .onChange(of: scenePhase) { _, phase in
            lock.activityChanged(to: AppActivity(phase), isSignedIn: session.state.isSignedIn)
        }
        .onChange(of: session.state) { _, state in
            if case .signedOut = state { lock.sessionEnded() }
        }
    }

    @ViewBuilder private var restoring: some View {
        if let failure = session.restoreFailure {
            ErrorStateView(
                title: Text("auth.restore.error.title", bundle: .module),
                message: AuthMessage(failure).text,
                onRetry: { Task { await session.restore() } }
            )
            .safeAreaInset(edge: .bottom) {
                // Retrying may never work, for example when the server refuses this account.
                LogoutButton(viewModel: account).padding(DSSpacing.md)
            }
            .background(DSColor.background)
        } else {
            LoadingView(message: Text("auth.restoring", bundle: .module))
                .background(DSColor.background)
        }
    }
}

private extension AppActivity {
    init(_ phase: ScenePhase) {
        switch phase {
        case .active: self = .active
        case .background: self = .background
        case .inactive: self = .inactive
        @unknown default: self = .inactive
        }
    }
}
