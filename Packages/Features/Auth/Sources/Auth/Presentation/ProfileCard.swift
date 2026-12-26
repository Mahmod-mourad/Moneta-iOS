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
                    Avatar(font: .largeTitle)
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

private struct Avatar: View {
    let font: Font

    var body: some View {
        Image(systemName: "person.crop.circle.fill")
            .font(font)
            .foregroundStyle(DSColor.accent)
            .accessibilityHidden(true)
    }
}

/// The card with the profile that the session knows.
struct ProfileCardHost: View {
    let session: SessionViewModel

    var body: some View { ProfileCard(profile: session.state.profile) }
}

/// Whose accounts these are, in one line, with a message under it when the last refresh failed.
struct ProfileLine: View {
    let session: SessionViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            if let profile = session.state.profile {
                HStack(spacing: DSSpacing.sm) {
                    Avatar(font: .title2)
                    Text(profile.displayName).font(DSFont.headline).foregroundStyle(DSColor.textPrimary)
                }
            }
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
