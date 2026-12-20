/// Saves the language the person picked.
struct ChangeLanguageUseCase {
    let repository: any LanguagePreferenceRepository

    func execute(_ language: AppLanguage) {
        repository.save(language)
    }
}
