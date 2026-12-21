@testable import Auth
import Foundation
import Testing

struct AccountStringsTests {
    private func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test func everyAccountStringExistsInEnglishAndArabic() throws {
        let english = try table("en")
        let arabic = try table("ar")
        for key in AccountNotice.allKeys + AccountSectionView.keys + LockNotice.allKeys + LockView.keys {
            #expect(english[key] != nil, "missing English for \(key)")
            #expect(arabic[key] != nil, "missing Arabic for \(key)")
            #expect(arabic[key] != english[key], "Arabic for \(key) is the English text")
        }
    }
}
