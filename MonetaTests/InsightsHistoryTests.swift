import Accounts
import Core
@testable import Budgets
import Foundation
@testable import Insights
@testable import Moneta
import MonetaNetworking
import Sync
import Synchronization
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

/// The bank opens a second account after the phone read the list. Its only payment is there from the start.
private final class GrowingBank: HTTPTransport {
    private let isLarger = Mutex(false)
    func openAccount() { isLarger.withLock { $0 = true } }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let body = if request.url?.path == "/accounts" {
            #"{"items":[{"id":"a","name":"A","type":"current","currency":"EUR","balance":"1.00"}"#
                + (isLarger.withLock { $0 }
                    ? #",{"id":"b","name":"B","type":"current","currency":"EUR","balance":"1.00"}]}"# : "]}")
        } else if request.url?.path.contains("/b/") == true {
            #"{"items":[{"id":"t","accountId":"b","bookedAt":"\#(Date.now.formatted(.iso8601))","amount":"-90.00","#
                + #""currency":"EUR","merchant":"M","category":"Groceries","description":"d"}],"nextCursor":null}"#
        } else {
            #"{"items":[],"nextCursor":null}"#
        }
        return HTTPResponse(status: 200, data: Data(body.utf8))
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

    /// A budget alert in the background is checked before any screen reads the accounts again.
    @Test func aNewAccountIsAskedForBeforeItsPaymentsAreAddedUp() async throws {
        let bank = GrowingBank()
        let client = APIClient(configuration: APIClientConfiguration(baseURL: URL(filePath: "/")), transport: bank)
        let accounts = AccountsModule(client: client, storeURL: nil, connectivity: Offline())
        let directory = accounts.makeDirectory()
        let transactions = TransactionsModule(
            client: client, storeURL: nil, connectivity: Offline(), sync: SyncEngine(url: nil)
        ) { try await directory().map { TransactionsAccount(id: $0.id, name: $0.name) } }
        let date = Date.now.addingTimeInterval(-86400)
        let spending = UserSession.budgetSpending(accounts: accounts, transactions: transactions)
        #expect(try await spending(date).items.isEmpty)
        bank.openAccount()
        #expect(try await spending(date).items.count == 1)
        bank.openAccount()
        let insights = UserSession.insightsHistory(accounts: accounts, transactions: transactions)
        #expect(try await insights(date).transactions.count == 1)
    }
}
