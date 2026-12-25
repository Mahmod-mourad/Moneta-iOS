import Foundation
import MonetaNetworking
import Testing
@testable import Moneta

/// The history of the "Moneta Demo" scheme.
struct StandInDemoTests {
    private struct Page: Decodable {
        struct Item: Decodable, Equatable { let id, bookedAt, merchant, category, amount, currency: String }
        let items: [Item]
        let nextCursor: String?
    }

    /// Christmas afternoon, so that the salary and the rent of four months are in it.
    private static let now = Date(timeIntervalSince1970: 1_798_207_200)

    private func demo(now: Date = now) throws -> StandInDemo {
        try #require(StandInDemo(arguments: ["-standInDemo"], now: now))
    }

    private func page(
        _ demo: StandInDemo, account: String = "acc_main", query: String = "limit=500", sent: [StandInDemo.Row] = []
    ) throws -> Page {
        let url = try #require(URL(string: "http://localhost/accounts/\(account)/transactions?\(query)"))
        return try JSONDecoder().decode(Page.self, from: demo.page(for: url, sent: sent).data)
    }

    @Test func itIsOnlyThereWhenItIsAskedFor() {
        #expect(StandInDemo(arguments: ["-uiTesting"]) == nil)
    }

    @Test func aDayGivesTheSameRowsAtEveryStart() throws {
        let yesterday = Self.now.addingTimeInterval(-86400)
        let first = try page(demo(now: yesterday)).items
        let second = try page(demo()).items
        #expect(first.count > 100)
        #expect(second.filter { row in first.contains { $0.id == row.id } }.prefix(100) == first.prefix(100))
    }

    @Test(arguments: ["acc_main", "acc_travel", "acc_savings"])
    func rowsAreNewestFirstAndNeverInTheFuture(account: String) throws {
        let items = try page(demo(), account: account).items
        #expect(!items.isEmpty)
        #expect(items.map(\.bookedAt) == items.map(\.bookedAt).sorted(by: >))
        #expect(Set(items.map(\.id)).count == items.count)
        let now = Self.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
        #expect(items.allSatisfy { $0.bookedAt <= now })
    }

    @Test func everyRowCanBeReadPageByPage() throws {
        let demo = try demo()
        let all = try page(demo).items
        var read: [Page.Item] = []
        var cursor: String? = "0"
        while let next = cursor {
            let part = try page(demo, query: "limit=50&cursor=\(next)")
            read += part.items
            cursor = part.nextCursor
        }
        #expect(read == all)
    }

    @Test func aTransferIsOnTopAndCanBeFound() throws {
        let sent = StandInDemo.Row(
            id: "trf_00001", bookedAt: Self.now, merchant: "Omar Saleh", category: "Transfer", cents: -2_505
        )
        let demo = try demo()
        #expect(try page(demo, sent: [sent]).items.first?.amount == "-25.05")
        #expect(try page(demo, query: "q=omar", sent: [sent]).items.map(\.id) == ["trf_00001"])
        #expect(try page(demo, account: "acc_savings", sent: [sent]).items.contains { $0.id == "trf_00001" } == false)
    }
}
