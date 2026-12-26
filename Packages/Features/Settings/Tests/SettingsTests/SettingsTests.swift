import Foundation
import Testing
@testable import Settings

private final class FakeRepository: LanguagePreferenceRepository {
    var stored: AppLanguage?
    func load() -> AppLanguage? { stored }
    func save(_ language: AppLanguage) { stored = language }
}

struct AppLanguageTests {
    @Test func arabicIsRightToLeft() { #expect(AppLanguage.arabic.isRightToLeft) }
    @Test func englishIsLeftToRight() { #expect(!AppLanguage.english.isRightToLeft) }
    @Test func germanIsLeftToRight() { #expect(!AppLanguage.german.isRightToLeft) }
    @Test func explicitLanguagesUseTheirOwnLocale() {
        #expect(AppLanguage.german.locale.identifier == "de")
        #expect(AppLanguage.arabic.locale.identifier == "ar")
        #expect(AppLanguage.english.locale.identifier == "en")
    }
}

struct LanguageUseCaseTests {
    @Test func loadsSystemWhenNothingSaved() {
        let repo = FakeRepository()
        #expect(LoadLanguageUseCase(repository: repo).execute() == .system)
    }

    @Test func changeThenLoadReturnsTheChoice() {
        let repo = FakeRepository()
        ChangeLanguageUseCase(repository: repo).execute(.arabic)
        #expect(LoadLanguageUseCase(repository: repo).execute() == .arabic)
    }
}

struct UserDefaultsRepositoryTests {
    private func makeDefaults() -> UserDefaults {
        let name = "settings-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func roundTripsALanguage() {
        let repo = UserDefaultsLanguageRepository(defaults: makeDefaults())
        repo.save(.english)
        #expect(repo.load() == .english)
    }

    @Test func returnsNilForGarbage() {
        let defaults = makeDefaults()
        defaults.set("klingon", forKey: UserDefaultsLanguageRepository.key)
        #expect(UserDefaultsLanguageRepository(defaults: defaults).load() == nil)
    }
}

@MainActor
struct SettingsViewModelTests {
    @Test func selectingUpdatesStateAndSaves() {
        let repo = FakeRepository()
        let model = SettingsViewModel(
            load: LoadLanguageUseCase(repository: repo),
            change: ChangeLanguageUseCase(repository: repo)
        )
        model.select(.arabic)
        #expect(model.language == .arabic)
        #expect(repo.stored == .arabic)
    }
}
