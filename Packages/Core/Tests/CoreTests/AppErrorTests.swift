@testable import Core
import Testing

struct AppErrorTests {
    /// Every kind of error, with the code the logs and dashboards rely on.
    /// The `switch` has no `default`, so adding a case to `AppError` fails the build here
    /// until the new case gets a line in this table.
    private static func expectedCode(for error: AppError) -> String {
        switch error {
        case let .validation(field): "validation.\(field)"
        case .notFound: "not_found"
        case .offline: "offline"
        case .unauthorized: "unauthorized"
        case .sessionExpired: "session_expired"
        case .timeout: "timeout"
        case .rateLimited: "rate_limited"
        case .serverUnavailable: "server_unavailable"
        case .unknown: "unknown"
        }
    }

    private static let all: [AppError] = [
        .validation(field: "email"), .notFound, .offline, .unauthorized, .sessionExpired,
        .timeout, .rateLimited, .serverUnavailable, .unknown
    ]

    @Test(arguments: all)
    func codeIsStable(error: AppError) {
        #expect(error.code == Self.expectedCode(for: error))
    }

    @Test func codesAreUnique() {
        let codes = Self.all.map(\.code)
        #expect(Set(codes).count == codes.count)
    }

    @Test func validationCodeNamesTheField() {
        #expect(AppError.validation(field: "password").code == "validation.password")
    }

    @Test func validationErrorsForDifferentFieldsAreDifferent() {
        #expect(AppError.validation(field: "email") != AppError.validation(field: "password"))
        #expect(AppError.validation(field: "email") == AppError.validation(field: "email"))
    }

    @Test func unauthorizedAndSessionExpiredAreDifferentKinds() {
        // Wrong credentials and an ended session need different screens, so they must not merge.
        #expect(AppError.unauthorized != AppError.sessionExpired)
    }
}
