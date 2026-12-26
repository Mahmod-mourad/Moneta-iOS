import Foundation
import Testing
@testable import Budgets

struct BudgetLinkTests {
    private func link(_ text: String) -> BudgetLink? { URL(string: text).flatMap { BudgetLink($0) } }

    @Test func ownLinksOpen() {
        #expect(link("moneta://budgets") == .list)
        #expect(link("moneta://budgets/Groceries") == .budget("Groceries"))
        #expect(BudgetLink(userInfo: BudgetLink.userInfo(for: "Rent")) == .budget("Rent"))
    }

    @Test(arguments: [
        "https://budgets/Groceries", "moneta://transfers/Groceries", "moneta://budgets/Salary",
        "moneta://budgets/Groceries/delete", "moneta://budgets/Groceries?limit=1", "moneta://budgets/Groceries#x",
        "moneta://me@budgets/Groceries", "moneta://budgets:80/Groceries", "moneta://budgets/..%2FRent"
    ])
    func everythingElseIsIgnored(text: String) {
        #expect(link(text) == nil)
    }

    @Test func aNotificationWithoutALinkOfOursIsIgnored() {
        #expect(BudgetLink(userInfo: [:]) == nil)
        #expect(BudgetLink(userInfo: ["link": 5]) == nil)
        #expect(BudgetLink(userInfo: ["link": "https://example.com"]) == nil)
    }
}
