#if DEBUG
    import Foundation
    import MonetaNetworking

    /// The bank's data in UI tests, so they do not depend on the mock API running.
    struct StandInBank: HTTPTransport {
        private static let accounts = """
        {"items":[
        {"id":"acc_main","name":"Main Account","type":"current","currency":"EUR","balance":"4820.35"},
        {"id":"acc_travel","name":"Travel Card","type":"travel","currency":"USD","balance":"1294.80"},
        {"id":"acc_savings","name":"Savings","type":"savings","currency":"AED","balance":"21500.00"}
        ]}
        """

        func send(_ request: URLRequest) async throws -> HTTPResponse {
            guard request.url?.path == "/accounts" else { return HTTPResponse(status: 404) }
            return HTTPResponse(status: 200, data: Data(Self.accounts.utf8))
        }
    }
#endif
