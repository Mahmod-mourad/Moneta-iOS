import Foundation

/// An email and password that passed the checks the app can do on its own.
///
/// These checks only stop obviously wrong input before it goes over the network. The server
/// decides whether the account exists and the password is right, and the app never tells the
/// two apart. Sign-in does not check password strength: that is a sign-up rule.
struct Credentials: Equatable, Sendable {
    /// The email without spaces around it. Its case is kept: the server normalizes it.
    let email: String

    /// The password exactly as typed. It is never trimmed.
    let password: String

    /// The most the server accepts (see the mock API's `LoginRequest`).
    static let maxEmailLength = 254
    static let maxPasswordLength = 128

    /// - Throws: ``CredentialsError``. The email is checked before the password.
    init(email: String, password: String) throws(CredentialsError) {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw .emptyEmail }
        guard Self.looksLikeAnEmail(trimmed) else { throw .invalidEmail }
        guard !password.isEmpty else { throw .emptyPassword }
        guard password.count <= Self.maxPasswordLength else { throw .passwordTooLong }
        self.email = trimmed
        self.password = password
    }

    /// One `@`, something on both sides, and a dotted domain with no empty part. No spaces.
    private static func looksLikeAnEmail(_ text: String) -> Bool {
        guard text.count <= maxEmailLength, !text.contains(where: \.isWhitespace) else { return false }
        let parts = text.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let labels = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return labels.count >= 2 && labels.allSatisfy { !$0.isEmpty }
    }
}

extension Credentials: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    var description: String { "Credentials(email: \(email), password: <redacted>)" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: ["email": email]) }
}
