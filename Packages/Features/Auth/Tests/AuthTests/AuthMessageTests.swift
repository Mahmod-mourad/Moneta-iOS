@testable import Auth
import Core
import Foundation
import Testing

struct AuthMessageTests {
    @Test(arguments: [
        (error: AppError.unauthorized, key: "auth.error.unauthorized"),
        (error: .rateLimited, key: "auth.error.rateLimited"),
        (error: .offline, key: "auth.error.offline"),
        (error: .timeout, key: "auth.error.timeout"),
        (error: .serverUnavailable, key: "auth.error.serverUnavailable"),
        (error: .sessionExpired, key: "auth.error.sessionExpired"),
        (error: .notFound, key: "auth.error.unknown"),
        (error: .validation(field: "request"), key: "auth.error.unknown"),
        (error: .unknown, key: "auth.error.unknown")
    ])
    func eachErrorHasItsOwnMessage(error: AppError, key: String) {
        #expect(AuthMessage(error).key == key)
    }

    @Test(arguments: [
        (error: CredentialsError.emptyEmail, key: "auth.error.email.empty"),
        (error: .invalidEmail, key: "auth.error.email.invalid"),
        (error: .emptyPassword, key: "auth.error.password.empty"),
        (error: .passwordTooLong, key: "auth.error.password.tooLong")
    ])
    func eachInputErrorHasItsOwnMessage(error: CredentialsError, key: String) {
        #expect(AuthMessage(error).key == key)
    }

    // MARK: Strings

    private func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test func everyMessageExistsInEnglishAndArabic() throws {
        let english = try table("en")
        let arabic = try table("ar")
        for key in AuthMessage.allKeys {
            #expect(english[key] != nil, "missing English for \(key)")
            #expect(arabic[key] != nil, "missing Arabic for \(key)")
        }
    }

    @Test func everyEnglishKeyHasAnArabicTranslationThatIsNotTheEnglishText() throws {
        let english = try table("en")
        let arabic = try table("ar")
        #expect(!english.isEmpty)
        for (key, text) in english {
            let translated = try #require(arabic[key], "missing Arabic for \(key)")
            #expect(translated != text, "Arabic for \(key) is the English text")
        }
    }
}
