/// Which form field a validation problem belongs to, so the screen can show it next to that field.
enum CredentialsField: Equatable, Sendable {
    case email
    case password
}

/// Why an email and password cannot be sent to the server.
enum CredentialsError: Error, Equatable, Sendable {
    case emptyEmail
    case invalidEmail
    case emptyPassword
    case passwordTooLong

    var field: CredentialsField {
        switch self {
        case .emptyEmail, .invalidEmail: .email
        case .emptyPassword, .passwordTooLong: .password
        }
    }
}
