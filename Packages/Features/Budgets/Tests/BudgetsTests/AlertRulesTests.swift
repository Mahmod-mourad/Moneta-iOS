import Foundation
import Testing
@testable import Budgets

struct AlertRulesTests {
    private let near = BudgetAlert(category: "Groceries", month: "2026-12", kind: .near)
    private let reached = BudgetAlert(category: "Groceries", month: "2026-12", kind: .reached)

    private func plan(
        _ spent: String, known: Set<BudgetAlert> = [], settings: AlertSettings = AlertSettings()
    ) -> AlertRules.Plan {
        AlertRules.plan(for: overview([progress(spent)]), known: known, settings: settings)
    }

    @Test func eachAlertIsGivenOnce() {
        #expect(plan("79.99") == .init())
        #expect(plan("80.00") == .init(post: [near], known: [near]))
        #expect(plan("85.00", known: [near]) == .init(known: [near]))
        #expect(plan("100.00", known: [near]) == .init(post: [reached], remove: [near], known: [near, reached]))
        #expect(plan("140.00", known: [near, reached]) == .init(known: [near, reached]))
    }

    @Test func jumpingOverBothGivesOnlyTheStrongerOne() {
        #expect(plan("120.00") == .init(post: [reached], known: [reached]))
        #expect(plan("90.00", known: [reached]) == .init(remove: [reached], known: [near]), "Coming down is no news")
    }

    /// A refund, a higher limit or a removed budget.
    @Test func whatIsNoLongerTrueIsTakenBackAndCanComeAgain() {
        #expect(plan("10.00", known: [near, reached]) == .init(remove: [near, reached]))
        #expect(plan("90.00", known: [near, reached]) == .init(remove: [reached], known: [near]))
        #expect(plan("80.00", known: plan("10.00", known: [near]).known).post == [near])
        let none = AlertRules.plan(for: overview([]), known: [near], settings: AlertSettings())
        #expect(none == .init(remove: [near]))
    }

    @Test func aNewMonthStartsAgain() {
        let january = BudgetMonth(containing: moment("2027-01-02T00:00:00Z"), calendar: calendar())
        let result = AlertRules.plan(
            for: overview([progress("90.00")], month: january), known: [near], settings: AlertSettings()
        )
        let new = BudgetAlert(category: "Groceries", month: "2027-01", kind: .near)
        #expect(result == .init(post: [new], known: [near, new]))
    }

    @Test func whatIsOlderThanLastMonthIsForgottenAndStaysInTheList() {
        let february = BudgetMonth(containing: moment("2027-02-02T00:00:00Z"), calendar: calendar())
        let result = AlertRules.plan(for: overview([], month: february), known: [near], settings: AlertSettings())
        #expect(result == .init())
    }

    /// As without the permission: what is still true is told when it is wanted.
    @Test func whatIsSwitchedOffIsGivenWhenItIsWantedAgain() {
        var settings = AlertSettings()
        settings.isNearOn = false
        #expect(plan("85.00", settings: settings) == .init())
        #expect(plan("85.00", known: [near], settings: settings) == .init(known: [near]), "It was told before")
        #expect(plan("100.00", known: [near], settings: settings).post == [reached])
        settings = AlertSettings()
        settings.isReachedOn = false
        #expect(plan("120.00", settings: settings) == .init(post: [near], known: [near]))
        #expect(plan("120.00", known: [near], settings: settings) == .init(known: [near]))
        #expect(plan("120.00", known: [near]).post == [reached])
    }

    /// Nobody has seen an alert that waits for the morning.
    @Test func aWaitingAlertCountsAsNotSeen() {
        let items = overview([progress("120.00")])
        let both = AlertRules.plan(for: items, known: [near], settings: AlertSettings(), waiting: [near.id])
        #expect(both == .init(post: [reached], remove: [near], known: [reached]))
        let down = overview([progress("90.00")])
        let back = AlertRules.plan(for: down, known: [reached], settings: AlertSettings(), waiting: [reached.id])
        #expect(back == .init(post: [near], remove: [reached], known: [near]))
    }

    @Test(arguments: [
        ("2026-12-10T21:59:00Z", nil), ("2026-12-10T22:00:00Z", "2026-12-11T08:00:00Z"),
        ("2026-12-11T03:00:00Z", "2026-12-11T08:00:00Z"), ("2026-12-11T08:00:00Z", nil)
    ])
    func quietHoursGoPastMidnight(now: String, expected: String?) {
        let hours = QuietHours(isOn: true)
        #expect(hours.delivery(at: moment(now), calendar: calendar()) == expected.map(moment))
    }

    @Test func quietHoursInsideOneDayAndSwitchedOff() {
        let hours = QuietHours(isOn: true, start: 13 * 60, end: 15 * 60 + 30)
        let two = moment("2026-12-10T14:00:00Z")
        #expect(hours.delivery(at: two, calendar: calendar()) == moment("2026-12-10T15:30:00Z"))
        #expect(QuietHours(isOn: false, start: 0, end: 1439).delivery(at: two, calendar: calendar()) == nil)
        #expect(QuietHours(isOn: true, start: 60, end: 60).delivery(at: two, calendar: calendar()) == nil)
    }

    /// In Berlin the clock jumps from 2:00 to 3:00 in this night.
    @Test func aMissingHourDoesNotLoseTheAlert() {
        let hours = QuietHours(isOn: true, start: 22 * 60, end: 2 * 60 + 30)
        let late = moment("2027-03-27T23:00:00Z")
        #expect(hours.delivery(at: late, calendar: calendar("Europe/Berlin")) == moment("2027-03-28T01:00:00Z"))
    }
}
