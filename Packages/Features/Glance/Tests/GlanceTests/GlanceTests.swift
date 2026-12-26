import Core
import Foundation
@testable import Glance
import Testing

enum Fixtures {
    static let now = Date(timeIntervalSince1970: 1_797_000_000)
    static let month = DateInterval(start: now.addingTimeInterval(-10 * 86400), end: now.addingTimeInterval(3 * 86400))

    static func money(_ text: String) -> Money { Money(amount: Decimal(string: text) ?? .nan, currency: .eur) }

    static func budget(_ category: String, _ percent: Int, _ level: GlanceBudget.Level = .fine) -> GlanceBudget {
        GlanceBudget(
            category: category, name: category, limit: money("100"), spent: money("\(percent)"),
            percent: percent, level: level
        )
    }

    static func numbers(total: String = "1234.56", budgets: [GlanceBudget]? = [budget("Dining", 40)]) -> GlanceNumbers {
        GlanceNumbers(total: money(total), monthSpending: money("40"), budgets: budgets, month: month)
    }

    static func folder() -> URL { URL.temporaryDirectory.appending(path: "GlanceTests-\(UUID().uuidString)") }
}

struct GlanceStoreTests {
    private let folder = Fixtures.folder()

    @Test func whatIsWrittenIsReadAgain() throws {
        let glance = Glance(savedAt: Fixtures.now, language: "ar", content: .shown(Fixtures.numbers()))
        try GlanceStore(folder: folder).write(glance)
        #expect(GlanceStore(folder: folder).read() == glance)
    }

    @Test func theNumbersAreLeftOutOfBackups() throws {
        try GlanceStore(folder: folder).write(Glance(savedAt: Fixtures.now, language: "en", content: .hidden))
        let values = try folder.appending(path: "Glance").resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }

    @Test func hiddenBalancesAreNotInTheFile() throws {
        let store = GlanceStore(folder: folder)
        try store.write(Glance(savedAt: Fixtures.now, language: "en", content: .shown(Fixtures.numbers())))
        try store.write(Glance(savedAt: Fixtures.now, language: "en", content: .hidden))
        let file = folder.appending(path: "Glance/glance.json")
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(!text.contains("1234"))
        #expect(!text.contains("Dining"))
    }

    @Test func aFileThatIsDamagedOrFromAnotherVersionIsNothing() throws {
        let store = GlanceStore(folder: folder)
        var glance = Glance(savedAt: Fixtures.now, language: "en", content: .shown(Fixtures.numbers()))
        glance.version = 2
        try store.write(glance)
        #expect(store.read() == nil)
        try Data("{".utf8).write(to: folder.appending(path: "Glance/glance.json"))
        #expect(store.read() == nil)
    }

    @Test func withoutASharedFolderNothingHappens() throws {
        let store = GlanceStore(folder: nil)
        try store.write(Glance(savedAt: Fixtures.now, language: "en", content: .hidden))
        try store.markSeen(["a"])
        try store.remove()
        #expect(store.read() == nil)
        #expect(store.seen().isEmpty)
    }

    @Test func seenWarningsStayAndDoNotGrowForever() throws {
        let store = GlanceStore(folder: folder)
        for index in 0..<60 { try store.markSeen(["w\(index)"]) }
        try store.markSeen(["w59"])
        #expect(store.seen().count == 40)
        #expect(store.seen().contains("w59"))
        #expect(!store.seen().contains("w0"))
        try store.remove()
        #expect(store.seen().isEmpty)
    }
}

struct GlanceTimelineTests {
    private func entries(_ content: Glance.Content, now: Date = Fixtures.now) -> [GlanceEntry] {
        GlanceTimeline.entries(for: Glance(savedAt: Fixtures.now, language: "en", content: content), seen: [], now: now)
    }

    @Test func withoutDataOrHiddenThereIsOneEntryWithoutNumbers() {
        #expect(GlanceTimeline.entries(for: nil, seen: [], now: Fixtures.now).map(\.state) == [.empty])
        #expect(entries(.hidden).map(\.state) == [.hidden])
    }

    @Test func numbersGetOldAndThenTheMonthEnds() {
        let numbers = Fixtures.numbers()
        let entries = entries(.shown(numbers))
        #expect(entries.map(\.date) == [Fixtures.now, Fixtures.now.addingTimeInterval(86400), Fixtures.month.end])
        #expect(entries.map(\.state) == [
            .shown(numbers, isOld: false), .shown(numbers, isOld: true), .shown(numbers.withoutMonth, isOld: true)
        ])
        #expect(numbers.withoutMonth.total == numbers.total)
        #expect(numbers.withoutMonth.budgets == nil)
    }

    @Test func inTheNextMonthOnlyTheTotalIsLeft() {
        let later = Fixtures.month.end.addingTimeInterval(60)
        #expect(entries(.shown(Fixtures.numbers()), now: later).map(\.state) == [
            .shown(Fixtures.numbers().withoutMonth, isOld: true)
        ])
    }

    @Test func aClockThatWasTurnedBackMakesThemOld() {
        let state = entries(.shown(Fixtures.numbers()), now: Fixtures.now.addingTimeInterval(-3600)).first?.state
        #expect(state == .shown(Fixtures.numbers(), isOld: true))
    }

    @Test func theFullestBudgetIsFirstAndNothingIsLeftOfAnOverspentOne() {
        let budgets = [
            Fixtures.budget("Rent", 40), Fixtures.budget("Dining", 130, .reached), Fixtures.budget("Fun", 40)
        ]
        let sorted = Fixtures.numbers(budgets: budgets).budgets
        #expect(sorted?.map(\.category) == ["Dining", "Fun", "Rent"])
        #expect(sorted?.first?.percentLeft == 0)
    }

    @Test func aWarningComesBackAtAnotherLevelAndInAnotherMonth() {
        let next = DateInterval(start: Fixtures.month.end, duration: 86400)
        let near = Fixtures.budget("Dining", 85, .near)
        let ids = [
            near.warningID(in: Fixtures.month), near.warningID(in: next),
            Fixtures.budget("Dining", 100, .reached).warningID(in: Fixtures.month)
        ]
        #expect(Set(ids).count == 3)
    }

    @Test func linksOpenOnlyOurOwnAddresses() throws {
        #expect(GlanceLink(try #require(URL(string: "moneta://home"))) == .home)
        for other in ["moneta://home/x", "moneta://home?a=1", "https://home", "moneta://settings"] {
            #expect(GlanceLink(try #require(URL(string: other))) == nil)
        }
        #expect(GlanceLink.budgets(category: "Rent")?.absoluteString == "moneta://budgets/Rent")
    }
}
