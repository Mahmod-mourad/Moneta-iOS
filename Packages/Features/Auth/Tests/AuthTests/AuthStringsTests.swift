@testable import Auth
import Foundation
import Testing

/// Text handed to the system, such as the Face ID prompt, has to follow the in-app language. The
/// view's environment locale does not reach it.
struct AuthStringsTests {
    @Test(arguments: [
        (key: "auth.lock.reason", language: "en", text: "Unlock Moneta"),
        (key: "auth.lock.reason", language: "ar", text: "افتح Moneta"),
        (key: "auth.account.appLock.reason", language: "en", text: "Turn on the app lock"),
        (key: "auth.account.appLock.reason", language: "ar", text: "تفعيل قفل التطبيق")
    ])
    func readsTheStringForTheGivenLanguage(key: String, language: String, text: String) {
        #expect(AuthStrings.string(key, locale: Locale(identifier: language)) == text)
    }
}
