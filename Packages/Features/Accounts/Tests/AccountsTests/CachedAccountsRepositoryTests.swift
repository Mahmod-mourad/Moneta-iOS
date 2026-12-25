import Core
import Foundation
import Testing
@testable import Accounts

struct CachedAccountsRepositoryTests {
    let server = FakeServer(json: twoAccounts)
    let moment = Date(timeIntervalSince1970: 1_000)

    private func repository(at url: URL? = nil) -> CachedAccountsRepository {
        let moment = moment
        return CachedAccountsRepository(client: server.client, storeURL: url) { moment }
    }

    @Test func hasNothingBeforeTheFirstRefresh() async {
        #expect(await repository().cached() == nil)
    }

    @Test func refreshSavesWhatTheServerSaid() async throws {
        let repository = repository()
        let fresh = try await repository.refresh()
        #expect(fresh.accounts.map(\.id) == ["a", "b"])
        #expect(fresh.accounts[1].balance == amount("10.50", .usd))
        #expect(await repository.cached() == fresh)
    }

    @Test func anEmptyListIsSavedAsEmptyNotAsNothing() async throws {
        let repository = repository()
        _ = try await repository.refresh()
        server.respond(json: #"{"items":[]}"#)
        _ = try await repository.refresh()
        #expect(await repository.cached()?.accounts == [])
    }

    @Test(arguments: [
        (code: URLError.Code.cannotConnectToHost, error: AppError.offline),
        (code: .timedOut, error: .timeout)
    ])
    func aFailedRefreshKeepsTheSavedAccounts(code: URLError.Code, error: AppError) async throws {
        let repository = repository()
        let saved = try await repository.refresh()
        server.fail(code)
        await #expect(throws: error) { try await repository.refresh() }
        #expect(await repository.cached() == saved)
    }

    @Test func serverAndDecodingFailuresAreTyped() async {
        server.respond(json: "{}", status: 500)
        await #expect(throws: AppError.serverUnavailable) { try await repository().refresh() }
        server.respond(json: "not json")
        await #expect(throws: AppError.unknown) { try await repository().refresh() }
    }

    @Test func skipsAnAccountItCannotRead() async throws {
        server.respond(json: """
        {"items":[
        {"id":"x","name":"X","type":"current","currency":"GBP","balance":"1.00"},
        {"id":"y","name":"Y","type":"current","currency":"EUR","balance":"1,00"},
        {"id":"z","name":"Z","type":"crypto","currency":"EUR","balance":"1.00"}
        ]}
        """)
        let fresh = try await repository().refresh()
        #expect(fresh.accounts.map(\.id) == ["z"])
        #expect(fresh.accounts[0].kind == .other)
        #expect(!fresh.isComplete)
    }

    @Test func theSavedAccountsSurviveARestartAndCanBeErased() async throws {
        let url = URL.temporaryDirectory.appending(path: "accounts-\(UUID().uuidString).store")
        let saved = try await repository(at: url).refresh()
        let reopened = repository(at: url)
        #expect(await reopened.cached() == saved)
        await reopened.erase()
        #expect(await reopened.cached() == nil)
    }

    /// Home still loads when a transfer is made. The balance from before the transfer arrives last.
    @Test func anOlderBalanceThatArrivesLateIsNotSaved() async throws {
        let server = HeldServer()
        let repository = CachedAccountsRepository(client: server.client, storeURL: nil)
        async let before = repository.refresh()
        await server.requests(1)
        async let after = repository.refresh()
        await server.requests(2)
        server.answer(1, balance: "50.00")
        _ = try await after
        server.answer(0, balance: "100.00")
        _ = try await before
        #expect(await repository.cached()?.accounts.first?.balance == amount("50.00"))
    }

    @Test func anAnswerThatWasOnItsWayWhenTheAccountsWereErasedIsNotSaved() async throws {
        let server = HeldServer()
        let repository = CachedAccountsRepository(client: server.client, storeURL: nil)
        async let late = repository.refresh()
        await server.requests(1)
        await repository.erase()
        server.answer(0, balance: "100.00")
        _ = try await late
        #expect(await repository.cached() == nil)
    }

    @Test func aBrokenStoreFileIsReplaced() async throws {
        let url = URL.temporaryDirectory.appending(path: "broken-\(UUID().uuidString).store")
        try Data("not a database".utf8).write(to: url)
        let repository = repository(at: url)
        #expect(await repository.cached() == nil)
        _ = try await repository.refresh()
        #expect(await repository.cached()?.accounts.count == 2)
    }
}
