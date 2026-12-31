import Core
import Foundation
@testable import Auth
@testable import Glance
@testable import Moneta
import MonetaNetworking
import Synchronization
import Testing
import Transfers

/// One account with two payments this month and a budget, and a switch that turns the bank off.
private final class Bank: HTTPTransport {
    static let now = Date(timeIntervalSince1970: 1_797_600_000)
    private let isDown = Mutex(false)

    func stop() { isDown.withLock { $0 = true } }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        if isDown.withLock({ $0 }) { throw URLError(.cannotConnectToHost) }
        let path = request.url?.path ?? ""
        let body = switch path {
        case "/accounts":
            #"{"items":[{"id":"a","name":"A","type":"current","currency":"EUR","balance":"100.00"}]}"#
        case "/budgets":
            #"{"items":[{"category":"Dining","limit":"50.00","currency":"EUR","warnAt":80,"version":1}]}"#
        case "/changes": #"{"items":[],"cursor":"1","hasMore":false}"#
        default:
            """
            {"items":[\(Self.row("2", daysAgo: 1)),\(Self.row("1", daysAgo: 12)),\(Self.row("0", daysAgo: 40))],
            "nextCursor":null}
            """
        }
        return HTTPResponse(status: 200, data: Data(body.utf8))
    }

    private static func row(_ id: String, daysAgo: Double) -> String {
        let date = now.addingTimeInterval(-daysAgo * 86400).formatted(.iso8601)
        return """
        {"id":"\(id)","accountId":"a","bookedAt":"\(date)","amount":"-22.00","currency":"EUR","description":"Cafe",\
        "merchant":"Cafe","category":"Dining"}
        """
    }
}

private struct Offline: ConnectivityMonitoring {
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

/// The numbers that leave the app, from the bank's answers to the file.
@MainActor
struct GlanceNumbersTests {
    private let bank = Bank()

    private func session() -> UserSession {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return UserSession(
            user: SessionUser(id: "a"), folder: nil,
            client: APIClient(configuration: configuration, transport: bank), connectivity: Offline(),
            defaults: UserDefaults(suiteName: "GlanceNumbers-\(UUID().uuidString)") ?? .standard,
            about: PersonDetails(profile: { nil }, language: { "en" }, locale: { Locale(identifier: "en") }),
            signer: PhoneTransferSigner(tag: "com.moneta.tests.glance")
        )
    }

    private func numbers(_ session: UserSession) async -> GlanceNumbers? {
        await session.glanceNumbers(locale: Locale(identifier: "en"), now: Bank.now, timeZone: .gmt)
    }

    /// 18 December 2026. A Hijri month would begin elsewhere and take in other payments.
    @Test func theMonthIsTheOneOfTheBankStatement() async throws {
        let session = session()
        await session.sync.sync()
        let found = try #require(await numbers(session))
        #expect(found.total == Money(amount: 100, currency: .eur))
        #expect(found.monthSpending == Money(amount: 44, currency: .eur))
        #expect(found.converted.isEmpty, "Everything is in euros")
        #expect(found.month.start.formatted(.iso8601) == "2026-12-01T00:00:00Z")
        #expect(found.month.end.formatted(.iso8601) == "2027-01-01T00:00:00Z")
        #expect(found.budgets?.map(\.percent) == [88])
        #expect(found.budgets?.first?.level == .near)
    }

    /// Saved rows are there, and would be written with the date of today.
    @Test func savedRowsAreNotPublishedAsNew() async throws {
        let session = session()
        await session.sync.sync()
        #expect(await numbers(session) != nil)
        bank.stop()
        #expect(await numbers(session) == nil)
    }

    @Test func aCancelledQuestionChangesNothing() async {
        let session = session()
        await session.sync.sync()
        let task = Task { await numbers(session) }
        task.cancel()
        #expect(await task.value == nil)
    }
}
