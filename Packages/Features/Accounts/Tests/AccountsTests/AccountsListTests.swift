import Core
import Foundation
import Testing
@testable import Accounts

private struct AlwaysOnline: ConnectivityMonitoring {
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

@MainActor
struct AccountsListTests {
    let server = FakeServer(json: twoAccounts)

    private func module() -> AccountsModule {
        AccountsModule(client: server.client, storeURL: nil, connectivity: AlwaysOnline())
    }

    @Test func hasTheServersAccountsWithTheirKind() async throws {
        let list = try await module().list()
        #expect(list.accounts.map(\.kind) == ["current", "travel"])
        #expect(list.isComplete)
        #expect(!list.isStale)
    }

    @Test func offlineGivesTheSavedOnesAndSaysSo() async throws {
        let module = module()
        _ = try await module.list()
        server.fail(.notConnectedToInternet)
        let list = try await module.list()
        #expect(list.accounts.map(\.id) == ["a", "b"])
        #expect(list.isStale)
    }

    @Test func offlineWithNothingSavedIsAnError() async {
        server.fail(.notConnectedToInternet)
        await #expect(throws: AppError.offline) { try await module().list() }
    }

    /// Also from the saved copy: the skipped account is still missing.
    @Test func aSkippedAccountIsSaidOnlineAndOffline() async throws {
        server.respond(json: """
        {"items":[{"id":"x","name":"X","type":"current","currency":"GBP","balance":"1.00"}]}
        """)
        let module = module()
        #expect(try await module.list().isComplete == false)
        server.fail(.notConnectedToInternet)
        #expect(try await module.list().isComplete == false)
    }
}
