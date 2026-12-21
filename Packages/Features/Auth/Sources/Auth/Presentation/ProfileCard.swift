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

/// Reads the signed-in profile from the session and hands it to ``ProfileCard``.
struct ProfileCardHost: View {
    let session: SessionViewModel

    var body: some View {
        ProfileCard(profile: session.state.profile)
    }
}
