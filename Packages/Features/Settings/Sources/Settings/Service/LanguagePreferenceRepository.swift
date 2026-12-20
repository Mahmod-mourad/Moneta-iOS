/// Where the chosen language is kept. The seam between the use cases and storage.
protocol LanguagePreferenceRepository {
    func load() -> AppLanguage?
    func save(_ language: AppLanguage)
}
