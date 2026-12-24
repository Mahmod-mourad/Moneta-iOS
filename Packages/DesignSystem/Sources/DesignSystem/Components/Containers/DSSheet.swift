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

    var body: some View {
        content.overlay { if scenePhase != .active { PrivacyCover() } }
    }
}
