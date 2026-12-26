import Foundation
@testable import Reports
import Testing

@Suite("The dates of a report")
struct ReportScopeTests {
    private let calendar = Fixtures.cairo

    private func period(_ length: PeriodLength, _ day: String) -> ReportPeriod {
        ReportPeriod(length, containing: Fixtures.date(day), calendar: calendar)
    }

    private func scope(_ length: PeriodLength, _ day: String, now: String) -> ReportScope {
        ReportScope(period: period(length, day), now: Fixtures.date(now), calendar: calendar)
    }

    @Test(arguments: [
        (PeriodLength.week, "2026-12-24 10:00", "2026-12-21", "2026-12-28"),
        (.month, "2026-02-28 23:59", "2026-02-01", "2026-03-01"),
        (.quarter, "2026-12-24", "2026-10-01", "2027-01-01"),
        (.quarter, "2026-05-31", "2026-04-01", "2026-07-01"),
        (.year, "2026-12-31 23:59:59", "2026-01-01", "2027-01-01")
    ])
    func periodsHaveTheRightEdges(length: PeriodLength, day: String, start: String, end: String) {
        let period = period(length, day)
        #expect(period.start == Fixtures.date(start))
        #expect(period.end == Fixtures.date(end))
    }

    @Test(arguments: PeriodLength.allCases)
    func goingBackAndForwardEndsWhereItBegan(length: PeriodLength) {
        let period = period(length, "2026-01-31")
        #expect(period.moved(by: -1, calendar: calendar).end == period.start)
        #expect(period.moved(by: -5, calendar: calendar).moved(by: 5, calendar: calendar) == period)
    }

    @Test func aWeekStartsWhereThePersonsWeekStarts() {
        let sunday = Fixtures.calendar("Africa/Cairo", firstWeekday: 1)
        let week = ReportPeriod(.week, containing: Fixtures.date("2026-12-24"), calendar: sunday)
        #expect(week.start == Fixtures.date("2026-12-20"))
    }

    @Test func aMonthThatIsGoingOnIsComparedWithTheSameDays() {
        let scope = scope(.month, "2026-12-03", now: "2026-12-03 09:00")
        #expect(scope.isPreviousCut)
        #expect(scope.previous == Fixtures.date("2026-11-01")..<Fixtures.date("2026-11-04"))
    }

    @Test func theSameDaysNeverReachIntoThisPeriod() {
        let scope = scope(.month, "2026-03-31", now: "2026-03-31 09:00")
        #expect(scope.previous == Fixtures.date("2026-02-01")..<Fixtures.date("2026-03-01"))
    }

    @Test func aFinishedMonthIsComparedWithAllOfTheOneBefore() {
        let scope = scope(.month, "2026-11-03", now: "2026-12-24")
        #expect(!scope.isPreviousCut)
        #expect(scope.previous == Fixtures.date("2026-10-01")..<Fixtures.date("2026-11-01"))
        #expect(scope.days.count == 30)
        #expect(scope.historyStart == Fixtures.date("2026-06-01"))
    }

    @Test func aYearShowsItsTwelveMonthsAndNeedsTheYearBefore() {
        let scope = scope(.year, "2026-06-01", now: "2026-12-24")
        #expect(scope.months.first == Fixtures.date("2026-01-01"))
        #expect(scope.months.count == 13)
        #expect(scope.historyStart == Fixtures.date("2025-01-01"))
    }

    /// Clocks change in Berlin on 25 October 2026, so that day has 25 hours.
    @Test func aDayWithAnExtraHourIsOneDay() {
        let berlin = Fixtures.calendar("Europe/Berlin")
        let month = ReportPeriod(.month, containing: Fixtures.date("2026-10-10", berlin), calendar: berlin)
        let scope = ReportScope(period: month, now: Fixtures.date("2026-12-24", berlin), calendar: berlin)
        #expect(scope.days.count == 31)
        #expect(scope.days.last == Fixtures.date("2026-10-31", berlin))
    }

    /// Its first day begins at 01:00. A payment at 00:30 a week later is in one week only.
    @Test func aWeekThatBeginsWithAClockChangeEndsAtMidnight() {
        let calendar = Fixtures.calendar("Africa/Cairo", firstWeekday: 6)
        let week = ReportPeriod(.week, containing: Fixtures.date("2026-04-25"), calendar: calendar)
        let next = week.moved(by: 1, calendar: calendar)
        #expect(week.start == Fixtures.date("2026-04-24 01:00"))
        #expect(week.end == Fixtures.date("2026-05-01") && next.start == week.end)
        #expect(next.moved(by: -1, calendar: calendar) == week)
        let scope = ReportScope(period: week, now: Fixtures.date("2026-06-01"), calendar: calendar)
        #expect(scope.days.count == 7)
        #expect(scope.days.dropFirst().allSatisfy { calendar.component(.hour, from: $0) == 0 })
    }

    /// Two days more would be compared with two days fewer if whole months were counted.
    @Test(arguments: [("2026-05-31", "2026-03-03"), ("2026-06-01", "2026-03-04"), ("2026-06-30", "2026-04-01")])
    func aQuarterIsComparedWithAsManyDays(now: String, end: String) {
        let scope = scope(.quarter, now, now: "\(now) 09:00")
        #expect(scope.previous == Fixtures.date("2026-01-01")..<Fixtures.date(end))
    }

    /// In Santiago 6 September 2026 begins at 01:00. The third day of a week is compared with three days, also when that
    /// day is the first one of this week or of the week before.
    @Test(arguments: [("2026-09-08", "2026-08-30", "2026-09-02"), ("2026-09-15", "2026-09-06 01:00", "2026-09-09")])
    func aClockChangeAtTheStartTakesNoDayAway(now: String, start: String, end: String) {
        let santiago = Fixtures.calendar("America/Santiago", firstWeekday: 1)
        let today = Fixtures.date("\(now) 09:00", santiago)
        let week = ReportPeriod(.week, containing: today, calendar: santiago)
        let scope = ReportScope(period: week, now: today, calendar: santiago)
        #expect(scope.previous == Fixtures.date(start, santiago)..<Fixtures.date(end, santiago))
    }

    /// In Cairo the clocks go from midnight to 01:00 on 24 April 2026.
    @Test func daysAfterTheClocksChangeStartAtMidnight() {
        let calendar = Fixtures.cairo
        let period = ReportPeriod(.month, containing: Fixtures.date("2026-04-10"), calendar: calendar)
        let scope = ReportScope(period: period, now: Fixtures.date("2026-04-30 00:30"), calendar: calendar)
        #expect(scope.days.count == 30)
        #expect(scope.days.allSatisfy { $0 == calendar.startOfDay(for: $0) })
        #expect(scope.days.last == Fixtures.date("2026-04-30"))
    }
}
