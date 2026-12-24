import Core
import SwiftUI

extension View {
    /// Resolved here and not by `Text`: a title that is on screen already keeps the old language otherwise (ADR 003).
    func budgetTitle(_ key: String) -> some View { modifier(BudgetTitle(key: key)) }

    /// Says an error aloud when `attempts` goes up. VoiceOver would otherwise stay on the button and say nothing.
    func announces(_ key: String?, after attempts: Int) -> some View {
        modifier(BudgetAnnouncement(key: key, attempts: attempts))
    }
}

private struct BudgetTitle: ViewModifier {
    let key: String
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View { content.navigationTitle(text(key, locale)) }
}

private struct BudgetAnnouncement: ViewModifier {
    let key: String?
    let attempts: Int
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content.onChange(of: attempts) {
            guard let key else { return }
            AccessibilityNotification.Announcement(text(key, locale)).post()
        }
    }
}

private func text(_ key: String, _ locale: Locale) -> String {
    Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
}
