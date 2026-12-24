import SwiftUI

/// Hides the content in the app switcher.
public struct PrivacyCover: View {
    public init() {}

    public var body: some View {
        Image(systemName: "lock.fill")
            .font(.largeTitle)
            .foregroundStyle(DSColor.accent)
            .accessibilityHidden(true)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DSColor.background)
            .ignoresSafeArea()
    }
}

extension View {
    /// Use this instead of `.sheet`. A sheet lies above the app, so it needs its own cover for the app switcher,
    /// and it does not get the direction of the language that was chosen in the app.
    public func dsSheet(
        isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        modifier(DSSheet(isPresented: isPresented, onDismiss: onDismiss, sheet: content))
    }
}

extension View {
    /// Use this instead of `.fullScreenCover`, for the same reasons.
    public func dsCover(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> some View) -> some View {
        modifier(DSCover(isPresented: isPresented, cover: content))
    }
}

private struct DSCover<Cover: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let cover: () -> Cover
    @Environment(\.layoutDirection) private var direction

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $isPresented) {
            CoveredWhenInactive(content: cover()).environment(\.layoutDirection, direction)
        }
    }
}

private struct DSSheet<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    @ViewBuilder let sheet: () -> Sheet
    @Environment(\.layoutDirection) private var direction

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            CoveredWhenInactive(content: sheet()).environment(\.layoutDirection, direction)
        }
    }
}

private struct CoveredWhenInactive<Content: View>: View {
    let content: Content
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.staysCoveredOnReturn) private var staysCovered
    @State private var isReturning = false

    var body: some View {
        content
            // The cover is only a picture. VoiceOver would still read what is under it.
            .accessibilityHidden(isReturning && staysCovered)
            .overlay { if scenePhase != .active || isReturning { PrivacyCover() } }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { isReturning = true }
            }
            .task(id: scenePhase) {
                guard scenePhase == .active, isReturning else { return }
                // Long enough for a sheet that goes away because the app is locked.
                if staysCovered { try? await Task.sleep(for: .milliseconds(700)) }
                isReturning = false
            }
    }
}

extension EnvironmentValues {
    /// Set when the app may lock itself on the way back from the background. An open sheet then keeps its cover for a
    /// moment, because it still slides away while the lock screen is there already.
    @Entry public var staysCoveredOnReturn = false
}
