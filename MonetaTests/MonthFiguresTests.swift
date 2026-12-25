import Budgets
import Core
import Foundation
@testable import Moneta
import Testing

/// The numbers on Home, and how long they are true.
@MainActor
struct MonthFiguresTests {
    private let december = DateInterval(
        start: Date(timeIntervalSince1970: 1_796_083_200), end: Date(timeIntervalSince1970: 1_798_761_600)
    )
    private var christmas: Date { december.start.addingTimeInterval(24 * 86400) }

    private func numbers(spent: Decimal?) -> MonthNumbers {
        MonthNumbers(
            total: nil, spending: spent.map { (Money(amount: $0, currency: .eur), false) },
            budgets: nil, month: december
        )
    }

    @Test func theLastNumbersStayWithoutAConnection() {
        let figures = MonthFigures()
        figures.show(numbers(spent: 44), now: christmas)
        figures.show(nil, now: christmas)
        #expect(figures.spent?.amount == 44)
    }

    @Test func theyDoNotGoIntoTheNextMonth() {
        let figures = MonthFigures()
        figures.show(numbers(spent: 44), now: christmas)
        figures.show(nil, now: december.end)
        #expect(figures.spent == nil)
    }

    @Test func aSumThatIsNotKnownAnyMoreIsNotShown() {
        let figures = MonthFigures()
        figures.show(numbers(spent: 44), now: christmas)
        figures.show(numbers(spent: nil), now: christmas)
        #expect(figures.spent == nil)
    }
}
