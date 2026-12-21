import DesignSystem
import SwiftUI

/// The lock screen. It replaces the app's content, so nothing is left underneath to read.
struct LockView: View {
    nonisolated static let keys = ["auth.lock.title", "auth.lock.unlock", "auth.lock.reason"]

    let viewModel: AppLockViewModel
    /// For Log out: the way out for someone who cannot pass the check.
    let account: AccountSectionViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @AccessibilityFocusState private var noticeFocused: Bool

    var body: some View {
        // Scrolls only when it does not fit (large text, landscape): both ways out stay reachable.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DSColor.background)
        // The prompt can only open while the app is active.
        .task(id: scenePhase == .active) {
            if scenePhase == .active { await viewModel.promptOnce(reason: reason) }
        }
        .onChange(of: viewModel.notice) { _, notice in
            if notice != nil { noticeFocused = true }
        }
    }

    private var content: some View {
        VStack(spacing: DSSpacing.lg) {
            LockIcon()
            Text("auth.lock.title", bundle: .module)
                .font(DSFont.title)
                .foregroundStyle(DSColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let notice = viewModel.notice {
                Text(LocalizedStringKey(notice.key), bundle: .module)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.danger)
                    .multilineTextAlignment(.center)
                    .accessibilityFocused($noticeFocused)
            }
            Button { Task { await viewModel.unlock(reason: reason) } } label: {
                Text("auth.lock.unlock", bundle: .module)
            }
            .buttonStyle(.ds(.primary, isLoading: viewModel.isUnlocking))
            LogoutButton(viewModel: account)
        }
        .padding(DSSpacing.lg)
        .frame(maxWidth: .infinity)
    }

    private var reason: String {
        AuthStrings.string("auth.lock.reason", locale: locale)
    }
}

/// Covers the content in the app switcher.
struct PrivacyCover: View {
    var body: some View {
        LockIcon()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DSColor.background)
            .ignoresSafeArea()
    }
}

private struct LockIcon: View {
    var body: some View {
        Image(systemName: "lock.fill")
            .font(.largeTitle)
            .foregroundStyle(DSColor.accent)
            .accessibilityHidden(true)
    }
}
