import DesignSystem
import SwiftUI

/// Who is signed in: name, email and since when. Shows nothing until a profile is known.
struct ProfileCard: View {
    let profile: UserProfile?
    @Environment(\.locale) private var locale

    var body: some View {
        if let profile {
            DSCard {
                HStack(spacing: DSSpacing.md) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(DSColor.accent)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: DSSpacing.xs) {
                        Text(profile.displayName)
                            .font(DSFont.headline)
                            .foregroundStyle(DSColor.textPrimary)
                        Text(profile.email)
                            .font(DSFont.caption)
                            .foregroundStyle(DSColor.textSecondary)
                        Text("auth.profile.memberSince \(memberSince(profile))", bundle: .module)
                            .font(DSFont.caption)
                            .foregroundStyle(DSColor.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Month and year. The server sends a calendar day, so it is shown in UTC: the device's time
    /// zone must not move it to the month before or after.
    private func memberSince(_ profile: UserProfile) -> String {
        profile.memberSince.formatted(Date.FormatStyle(locale: locale, timeZone: .gmt).month(.wide).year())
    }
}

/// Reads the signed-in profile from the session and hands it to ``ProfileCard``, with a message
/// under it when the last refresh failed.
struct ProfileCardHost: View {
    let session: SessionViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            ProfileCard(profile: session.state.profile)
            if let failure = session.refreshFailure {
                Label {
                    AuthMessage(failure).text
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                }
                .font(DSFont.caption)
                .foregroundStyle(DSColor.danger)
            }
        }
        .onChange(of: session.refreshFailure) { _, failure in
            guard let failure else { return }
            let message = AuthStrings.string(AuthMessage(failure).key, locale: locale)
            AccessibilityNotification.Announcement(message).post()
        }
    }
}
