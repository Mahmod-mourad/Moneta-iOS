import Core
import Foundation
@testable import Receipts
import Testing

struct MatcherTests {
    private func transaction(
        _ id: String, _ amount: String, _ date: String = "2026-12-21", _ merchant: String = "Shop",
        _ currency: Currency = .eur
    ) -> ReceiptTransaction {
        ReceiptTransaction(
            id: id, merchant: merchant, bookedAt: ReceiptFixture.date(date) ?? .distantPast,
            amount: Money(amount: Decimal(string: amount) ?? 0, currency: currency), category: "Dining"
        )
    }

    private func ids(
        _ transactions: [ReceiptTransaction], total: String? = "10.66", date: String? = "2026-12-21",
        merchant: String = "Café Roma"
    ) -> [String] {
        let details = ReceiptDetails(
            merchant: merchant,
            total: total.flatMap { Decimal(string: $0) }.map { Money(amount: $0, currency: .eur) },
            date: date.flatMap(ReceiptFixture.date)
        )
        return ReceiptMatcher.matches(for: details, in: transactions, calendar: ReceiptFixture.calendar).map(\.id)
    }

    @Test func theSameAmountOnTheNearestDayComesFirst() {
        #expect(ids([
            transaction("later", "-10.66", "2026-12-23"), transaction("same", "-10.66"),
            transaction("other", "-10.65")
        ]) == ["same", "later"])
    }

    @Test func theShopDecidesBetweenEquals() {
        let rows = [transaction("a", "-10.66"), transaction("b", "-10.66", "2026-12-21", "CAFE ROMA 12")]
        #expect(ids(rows).first == "b")
    }

    @Test func aTipIsMoreAndOnlyInTheSameShop() {
        #expect(ids([transaction("tip", "-12", "2026-12-22", "Cafe Roma")]) == ["tip"])
        #expect(ids([transaction("tip", "-12", "2026-12-22", "Harbour")]).isEmpty)
        #expect(ids([transaction("less", "-10", "2026-12-22", "Cafe Roma")]).isEmpty)
        #expect(ids([transaction("double", "-21", "2026-12-22", "Cafe Roma")]).isEmpty)
    }

    @Test func moneyThatCameInAndOtherCurrenciesAreNotOffered() {
        let dollars = transaction("usd", "-10.66", "2026-12-21", "Café Roma", .usd)
        #expect(ids([transaction("in", "10.66"), dollars]).isEmpty)
    }

    @Test(arguments: [("2026-12-19", false), ("2026-12-20", true), ("2026-12-28", true), ("2026-12-29", false)])
    func theBankMayTakeAWeek(booked: String, isOffered: Bool) {
        #expect(ids([transaction("a", "-10.66", booked)]).isEmpty != isOffered)
    }

    @Test func withoutADateTheAmountIsEnoughAndWithoutATotalNothingIs() {
        #expect(ids([transaction("a", "-10.66", "2026-12-01")], date: nil) == ["a"])
        #expect(ids([transaction("a", "-10.66", "2026-12-21", "Café Roma")], total: nil).isEmpty)
    }

    @Test func atMostThreeAreOffered() {
        #expect(ids((0..<9).map { transaction("\($0)", "-10.66") }).count == 3)
    }
}
