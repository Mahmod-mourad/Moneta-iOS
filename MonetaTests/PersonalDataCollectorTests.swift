@testable import Auth
import Core
import Foundation
@testable import Moneta
import MonetaNetworking
@testable import Privacy
import Testing
import Transfers

/// A bank where one kind of request can be broken.
private struct Bank: HTTPTransport {
    let broken: String?

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let path = request.url?.path ?? ""
        if path == broken { return HTTPResponse(status: 500) }
        let body = switch path {
        case "/accounts":
            #"{"items":[{"id":"a","name":"A","type":"current","currency":"EUR","balance":"100.00"}]}"#
        case "/budgets":
            #"{"items":[{"category":"Dining","limit":"50.00","currency":"EUR","warnAt":80,"version":1}]}"#
        default: #"{"items":[],"nextCursor":null}"#
        }
        return HTTPResponse(status: 200, data: Data(body.utf8))
    }
}

private struct Offline: ConnectivityMonitoring {
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

/// The app joins the features here, so none of them can test it.
@MainActor
struct PersonalDataCollectorTests {
    private func collect(broken: String? = nil) async throws -> PersonalData {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        let about = PersonDetails(
            profile: { AccountProfile(name: "A", email: "a@moneta.test", memberSince: .distantPast) },
            language: { "en" }, locale: { Locale(identifier: "en") }
        )
        let session = UserSession(
            user: SessionUser(id: "a"), folder: nil,
            client: APIClient(configuration: configuration, transport: Bank(broken: broken)), connectivity: Offline(),
            defaults: UserDefaults(suiteName: "Collector-\(UUID().uuidString)") ?? .standard, about: about,
            signer: PhoneTransferSigner(tag: "com.moneta.tests.collector")
        )
        return try await PersonalDataCollector(
            about: about, accounts: session.accounts, transactions: session.transactions, insights: session.insights,
            budgets: session.budgets, receipts: session.receipts, counts: session.counts
        ).collect()
    }

    @Test func everythingIsThere() async throws {
        let data = try await collect()
        #expect(data.accounts.map(\.id) == ["a"])
        #expect(data.budgets.map(\.category.name) == ["Dining"])
    }

    /// The accounts and payments are still worth having.
    @Test func budgetsThatCannotBeLoadedMakeItIncompleteAndNotImpossible() async throws {
        let data = try await collect(broken: "/budgets")
        #expect(data.accounts.map(\.id) == ["a"])
        #expect(data.budgets.isEmpty)
        #expect(!data.isComplete)
    }

    @Test func withoutTheAccountsThereIsNoExport() async {
        await #expect(throws: (any Error).self) { try await collect(broken: "/accounts") }
    }
}
