import Core
import Foundation
import MonetaNetworking
@testable import NetworkingBridge
import Testing

struct APIErrorMappingTests {
    @Test(arguments: [
        (api: APIError.unauthorized, app: AppError.unauthorized),
        (api: .sessionExpired, app: .sessionExpired),
        (api: .rateLimited(retryAfter: .seconds(5)), app: .rateLimited),
        (api: .rateLimited(retryAfter: nil), app: .rateLimited),
        (api: .server(status: 500), app: .serverUnavailable),
        (api: .server(status: 503), app: .serverUnavailable),
        (api: .timeout, app: .timeout),
        (api: .offline, app: .offline),
        (api: .notFound, app: .notFound),
        (api: .validation(status: 400, code: nil), app: .validation(field: "request")),
        (api: .forbidden, app: .unknown),
        (api: .conflict(code: nil), app: .unknown),
        (api: .invalidRequest, app: .unknown),
        (api: .unexpectedStatus(418), app: .unknown),
        (api: .decoding, app: .unknown),
        (api: .transport(code: -1200), app: .unknown),
        (api: .invalidResponse, app: .unknown)
    ])
    func translatesEachNetworkingErrorToAnAppError(api: APIError, app: AppError) {
        #expect(APIErrorMapping.translate(api) as? AppError == app)
    }

    @Test func anAppErrorPassesThroughUnchanged() {
        #expect(APIErrorMapping.translate(AppError.offline) as? AppError == .offline)
    }

    @Test func cancellationIsNeverTurnedIntoAFailure() {
        #expect(APIErrorMapping.translate(CancellationError()) is CancellationError)
    }

    @Test func anythingElseBecomesUnknownSoNoDriverErrorEscapesTheDataLayer() {
        struct Strange: Error {}
        #expect(APIErrorMapping.translate(Strange()) as? AppError == .unknown)
        #expect(APIErrorMapping.translate(KeychainError.interactionNotAllowed) as? AppError == .unknown)
    }
}
