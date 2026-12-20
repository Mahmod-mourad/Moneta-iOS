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

    /// The layout direction that matches the chosen language.
    public var layoutDirection: LayoutDirection {
        viewModel.language.isRightToLeft ? .rightToLeft : .leftToRight
    }

    /// The Settings screen.
    public func makeView() -> some View {
        SettingsView(viewModel: viewModel)
    }
}
