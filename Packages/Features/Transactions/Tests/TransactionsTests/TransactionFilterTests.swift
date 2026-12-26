import Core
import Foundation
import Testing
@testable import Transactions

struct TransactionFilterTests {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private let day = 24 * 60
    private func date(_ minute: Int) -> Date { row("", at: minute).bookedAt }

    private func item(_ id: String, at minute: Int, cents: Int64, account: String = "a") -> Transaction {
        Transaction(
            id: id, accountID: account, bookedAt: date(minute), summary: "", merchant: "",
            category: id == "rent" ? "Rent" : "Dining", amount: Money(minorUnits: cents, currency: .eur)
        )
    }

    private var rows: [Transaction] {
        [
            item("new", at: 3 * day, cents: -500),
            item("rent", at: 2 * day, cents: -90_000),
            item("pay", at: day + 5, cents: 2_000, account: "b"),
            item("old", at: day - 1, cents: -100)
        ]
    }

    private func ids(_ filter: TransactionFilter) -> [String] {
        filter.apply(to: rows, calendar: utc).map(\.id)
    }

    @Test func theDateRangeIncludesBothWholeDays() {
        var filter = TransactionFilter()
        filter.from = date(day + 600)
        filter.through = date(2 * day)
        #expect(ids(filter) == ["rent", "pay"])
    }

    @Test func categoriesAndAccountCombine() {
        var filter = TransactionFilter()
        filter.categories = ["Dining"]
        filter.accountID = "a"
        #expect(ids(filter) == ["new", "old"])
    }

    @Test func amountsIgnoreTheSignAndAreInclusive() {
        var filter = TransactionFilter(accountID: "a")
        filter.minimum = 5
        filter.maximum = 900
        #expect(ids(filter) == ["new", "rent"])
    }

    @Test func aRangeChosenBackwardsIsTurnedAround() {
        var dates = TransactionFilter(from: date(2 * day), through: date(day + 600))
        #expect(ids(dates) == ["rent", "pay"])
        dates.accountID = "a"
        #expect(ids(dates) == ["rent"])
        let amounts = TransactionFilter(accountID: "a", minimum: 900, maximum: 5)
        #expect(ids(amounts) == ["new", "rent"])
        #expect((amounts.normalized.minimum, amounts.normalized.maximum) == (5, 900))
    }

    @Test func sortsBySizeInsideOneAccount() {
        #expect(ids(TransactionFilter(accountID: "a", sort: .largest)) == ["rent", "new", "old"])
        #expect(ids(TransactionFilter(accountID: "a", sort: .smallest)) == ["old", "new", "rent"])
        #expect(ids(TransactionFilter(sort: .oldest)) == ["old", "pay", "rent", "new"])
    }

    @Test func amountRulesAreIgnoredAcrossAccounts() {
        let filter = TransactionFilter(minimum: 100, sort: .largest)
        #expect(filter.normalized.minimum == nil)
        #expect(ids(filter) == ["new", "rent", "pay", "old"])
    }

    @Test func historyIsNeededOnlyWhenTheAnswerCouldBeWrong() {
        let horizon = date(2 * day)
        let needs = { (filter: TransactionFilter) in filter.needsHistory(before: horizon, calendar: utc) }
        #expect(!needs(TransactionFilter()))
        #expect(needs(TransactionFilter(categories: ["Rent"])))
        #expect(needs(TransactionFilter(sort: .oldest)))
        #expect(!needs(TransactionFilter(from: date(3 * day))))
        #expect(needs(TransactionFilter(from: date(day))))
        #expect(needs(TransactionFilter(from: date(3 * day), through: date(day))))
    }
}
