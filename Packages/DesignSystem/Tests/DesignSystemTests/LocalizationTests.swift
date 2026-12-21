@testable import DesignSystem
import Foundation
import Testing

/// Every string the design system ships must exist in English and Arabic. The catalog is compiled
/// into one `.lproj` folder per language, so these tests read those folders directly.
struct LocalizationTests {
    private func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test func englishIsNotEmpty() throws {
        #expect(try !table("en").isEmpty)
    }

    @Test func everyEnglishKeyHasAnArabicTranslationThatIsNotTheEnglishText() throws {
        let english = try table("en")
        let arabic = try table("ar")
        for (key, text) in english {
            let translated = try #require(arabic[key], "missing Arabic for \(key)")
            #expect(!translated.isEmpty, "empty Arabic for \(key)")
            #expect(translated != text, "Arabic for \(key) is the English text")
        }
    }

    @Test(arguments: ["ds.field.password.show", "ds.field.password.hide"])
    func theRevealButtonHasBothLanguages(key: String) throws {
        #expect(try table("en")[key] != nil)
        #expect(try table("ar")[key] != nil)
    }
}
