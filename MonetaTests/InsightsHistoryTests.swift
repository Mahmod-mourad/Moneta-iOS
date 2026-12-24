import Accounts
import Core
import Foundation
import Insights
@testable import Moneta
import MonetaNetworking
import Sync
import Testing
import Transactions

private struct Offline: ConnectivityMonitoring {
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

/// One account in euros, and a second one whose currency the test chooses.
private struct Bank: HTTPTransport {
    let currency: String

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        guard request.url?.path == "/accounts" else {
            return HTTPResponse(status: 200, data: Data(#"{"items":[],"nextCursor":null}"#.utf8))
        }
        return HTTPResponse(status: 200, data: Data("""
        {"items":[{"id":"a","name":"A","type":"current","currency":"EUR","balance":"1.00"},
        {"id":"b","name":"B","type":"current","currency":"\(currency)","balance":"1.00"}]}
        """.utf8))
    }
}

/// The app joins two features here, so neither of them can test it.
@MainActor
struct InsightsHistoryTests {
    @Test(arguments: [("USD", true), ("GBP", false)])
    func anAccountTheAppCannotReadMakesEveryTotalIncomplete(currency: String, isComplete: Bool) async throws {
        let client = APIClient(
            configuration: APIClientConfiguration(baseURL: URL(filePath: "/")), transport: Bank(currency: currency)
        )
        let accounts = AccountsModule(client: client, storeURL: nil, connectivity: Offline())
        let directory = accounts.makeDirectory()
        let transactions = TransactionsModule(
            client: client, storeURL: nil, connectivity: Offline(), sync: SyncEngine(url: nil)
        ) { try await directory().map { TransactionsAccount(id: $0.id, name: $0.name) } }
        let history = try await UserSession.insightsHistory(accounts: accounts, transactions: transactions)(.now)
        #expect(history.isComplete == isComplete)
        let spending = try await UserSession.budgetSpending(accounts: accounts, transactions: transactions)(.now)
        #expect(spending.isComplete == isComplete)
        let report = try await UserSession.reportHistory(accounts: accounts, transactions: transactions)(.now)
        #expect(report.isComplete == isComplete)
    }
}
