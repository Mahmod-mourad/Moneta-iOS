import DesignSystem
import SwiftUI

struct SettingsView<Profile: View, AccountSection: View>: View {
    let viewModel: SettingsViewModel
    let profile: Profile
    let accountSection: AccountSection

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                profile
                Text("settings.language.title", bundle: .module)
                    .font(DSFont.headline)
                    .foregroundStyle(DSColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                DSCard {
                    VStack(spacing: 0) {
                        ForEach(AppLanguage.allCases, id: \.self) { language in
                            LanguageRow(language: language, isSelected: viewModel.language == language) {
                                viewModel.select(language)
                            }
                            if language != AppLanguage.allCases.last { Divider() }
                        }
                    }
                }
                Text("settings.language.footer", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                accountSection
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
    }
}

private struct LanguageRow: View {
    let language: AppLanguage
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack {
                name.font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(DSColor.accent)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: DSTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var name: Text {
        switch language {
        case .system: Text("settings.language.system", bundle: .module)
        case .english: Text(verbatim: "English")
        case .arabic: Text(verbatim: "العربية")
        case .german: Text(verbatim: "Deutsch")
        }
    }
}
