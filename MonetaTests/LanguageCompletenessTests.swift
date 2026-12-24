import Foundation
import Testing
@testable import Moneta

/// The built app is what ships, so these tests read its compiled tables and not the source catalogs.
struct LanguageCompletenessTests {
    private static let languages = ["en", "ar", "de"]

    /// The app and the resource bundle of every package that has text.
    private static var bundles: [Bundle] {
        let nested = Bundle.main.urls(forResourcesWithExtension: "bundle", subdirectory: nil) ?? []
        return ([Bundle.main] + nested.compactMap(Bundle.init(url:)))
            .filter { $0.path(forResource: "en", ofType: "lproj") != nil }
    }

    private func entries(_ bundle: Bundle, _ language: String) throws -> [String: String] {
        let folder = try #require(bundle.url(forResource: language, withExtension: "lproj"), "\(bundle) \(language)")
        var result: [String: String] = [:]
        for name in ["Localizable.strings", "Localizable.stringsdict", "InfoPlist.strings"] {
            let table = NSDictionary(contentsOf: folder.appendingPathComponent(name)) as? [String: Any] ?? [:]
            for (key, value) in table { result["\(name) \(key)"] = String(describing: value) }
        }
        return result
    }

    @Test func theAppDeclaresTheLanguagesItShips() {
        #expect(Set(Bundle.main.localizations).isSuperset(of: Self.languages))
        #expect(Self.bundles.count == 12, "The app and eleven packages have text")
    }

    @Test(arguments: ["ar", "de"])
    func everyTextExistsInEveryLanguage(language: String) throws {
        for bundle in Self.bundles {
            let english = try entries(bundle, "en")
            let translated = try entries(bundle, language)
            #expect(!english.isEmpty)
            #expect(Set(english.keys) == Set(translated.keys), "\(bundle.bundlePath)")
            #expect(translated.values.allSatisfy { !$0.isEmpty })
        }
    }
}
