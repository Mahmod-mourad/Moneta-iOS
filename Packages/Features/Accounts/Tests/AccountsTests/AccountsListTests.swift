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

    /// The history covers the saved accounts. One that could not be saved has no transactions in it.
    @Test func anAccountThatCouldNotBeSavedMakesTheListIncomplete() async throws {
        server.respond(json: """
        {"items":[
        {"id":"a","name":"Main","type":"current","currency":"EUR","balance":"1.00"},
        {"id":"big","name":"Big","type":"current","currency":"EUR","balance":"99999999999999999999.00"}
        ]}
        """)
        let module = module()
        let list = try await module.list()
        #expect(list.accounts.map(\.id) == ["a", "big"])
        #expect(!list.isComplete)
        #expect(try await module.makeCompleteness()() == false)

        // Offline the account is gone from the list, so this is the only sign of it.
        server.fail(.notConnectedToInternet)
        let saved = try await module.list()
        #expect(saved.accounts.map(\.id) == ["a"])
        #expect(!saved.isComplete)
    }

    @Test func aListThatWasSavedInFullIsComplete() async throws {
        let module = module()
        #expect(try await module.makeCompleteness()())
        server.fail(.notConnectedToInternet)
        #expect(try await module.makeCompleteness()())
        #expect(try await module.list().isComplete)
    }
}
