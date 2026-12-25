import Foundation
import Observation
import SwiftUI

/// The public entry point of the Settings feature. Everything else in the package is
/// internal; the app and other features go through this type only.
@MainActor
@Observable
public final class SettingsModule {
    private let viewModel: SettingsViewModel

    public init(defaults: UserDefaults = .standard) {
        let repository = UserDefaultsLanguageRepository(defaults: defaults)
        viewModel = SettingsViewModel(
            load: LoadLanguageUseCase(repository: repository),
            change: ChangeLanguageUseCase(repository: repository)
        )
    }

    /// The locale the whole app should render with.
    public var locale: Locale { viewModel.language.locale }

    /// `system`, `en`, `ar` or `de`, for the export of a person's data.
    public var languageCode: String { viewModel.language.rawValue }

    /// The layout direction that matches the chosen language.
    public var layoutDirection: LayoutDirection {
        viewModel.language.isRightToLeft ? .rightToLeft : .leftToRight
    }

    /// The Settings screen: `profile`, the language choice, then `accountSection`. Settings does not know what is in
    /// them: the app passes in the parts of other features.
    public func makeView(profile: some View, @ViewBuilder accountSection: () -> some View) -> some View {
        SettingsView(viewModel: viewModel, profile: profile, accountSection: accountSection())
    }
}
