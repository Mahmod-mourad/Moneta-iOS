@testable import Auth
import Foundation
import Testing

struct CredentialsTests {
    private func credentials(_ email: String, _ password: String = "moneta-demo-pass") throws -> Credentials {
        try Credentials(email: email, password: password)
    }

    // MARK: Accepted

    @Test func acceptsAnEmailAndAPassword() throws {
        let value = try credentials("demo@moneta.test")
        #expect(value.email == "demo@moneta.test")
        #expect(value.password == "moneta-demo-pass")
    }

    @Test func trimsSpacesAroundTheEmailButNeverTouchesThePassword() throws {
        let value = try credentials("  demo@moneta.test \n", " pass with spaces ")
        #expect(value.email == "demo@moneta.test")
        #expect(value.password == " pass with spaces ")
    }

    @Test(arguments: ["demo@moneta.test", "first.last+tag@sub.example.co.uk", "a@b.c", "UPPER@Example.COM"])
    func acceptsWellFormedEmails(email: String) throws {
        #expect(try credentials(email).email == email)
    }

    @Test func aPasswordMadeOfSpacesIsNotEmptyAndIsKeptAsTyped() throws {
        #expect(try credentials("demo@moneta.test", "    ").password == "    ")
    }

    // MARK: Email rules

    @Test(arguments: ["", "   ", "\n\t"])
    func rejectsAnEmptyEmail(email: String) {
        #expect(throws: CredentialsError.emptyEmail) { try credentials(email) }
    }

    @Test(arguments: [
        "demo", "demo@", "@moneta.test", "demo@moneta", "demo@@moneta.test", "a@b@c.com",
        "de mo@moneta.test", "demo@mon eta.test", "demo@moneta..test", "demo@.test", "demo@moneta."
    ])
    func rejectsAMalformedEmail(email: String) {
        #expect(throws: CredentialsError.invalidEmail) { try credentials(email) }
    }

    @Test func emailLengthLimitIsTheServersLimitOf254() throws {
        let tail = "@x.io"
        let longest = String(repeating: "a", count: 254 - tail.count) + tail
        #expect(longest.count == 254)
        #expect(try credentials(longest).email == longest)
        #expect(throws: CredentialsError.invalidEmail) { try credentials("a" + longest) }
    }

    // MARK: Password rules

    @Test func rejectsAnEmptyPassword() {
        #expect(throws: CredentialsError.emptyPassword) { try credentials("demo@moneta.test", "") }
    }

    @Test func passwordLengthLimitIsTheServersLimitOf128() throws {
        let longest = String(repeating: "p", count: 128)
        #expect(try credentials("demo@moneta.test", longest).password == longest)
        #expect(throws: CredentialsError.passwordTooLong) { try credentials("demo@moneta.test", longest + "p") }
    }

    @Test func checksTheEmailBeforeThePassword() {
        #expect(throws: CredentialsError.emptyEmail) { try credentials("", "") }
        #expect(throws: CredentialsError.invalidEmail) { try credentials("nope", "") }
    }

    @Test func eachErrorBelongsToOneField() {
        #expect(CredentialsError.emptyEmail.field == .email)
        #expect(CredentialsError.invalidEmail.field == .email)
        #expect(CredentialsError.emptyPassword.field == .password)
        #expect(CredentialsError.passwordTooLong.field == .password)
    }

    // MARK: Privacy

    @Test func printingCredentialsNeverShowsThePassword() throws {
        let value = try credentials("demo@moneta.test", "hunter2-secret")
        var dumped = ""
        dump(value, to: &dumped)
        for text in [value.description, value.debugDescription, "\(value)", String(reflecting: value), dumped] {
            #expect(!text.contains("hunter2"))
        }
    }
}
