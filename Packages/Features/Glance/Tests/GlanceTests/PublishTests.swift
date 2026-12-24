import Core
import Foundation
@testable import Glance
import Testing

@MainActor
struct PublishTests {
    @MainActor
    private final class World {
        var now = Fixtures.now
        var reloads = 0
        let folder = Fixtures.folder()
        let defaults = UserDefaults(suiteName: "GlanceTests-\(UUID().uuidString)") ?? .standard
        lazy var module = GlanceModule(
            folder: folder, defaults: defaults, now: { self.now }, reload: { self.reloads += 1 }
        )
        var saved: Glance? { GlanceStore(folder: folder).read() }

        func publish(
            _ numbers: GlanceNumbers? = Fixtures.numbers(), isLocked: Bool = false, language: String = "en"
        ) async {
            await module.publish(isLocked: isLocked, language: language) { numbers }
        }
    }

    private let world = World()

    @Test func theSameNumbersDoNotReloadTheWidgets() async {
        await world.publish()
        for _ in 0..<20 { await world.publish() }
        #expect(world.reloads == 1)
        await world.publish(Fixtures.numbers(total: "1"))
        await world.publish(Fixtures.numbers(total: "1"), language: "ar")
        #expect(world.reloads == 3)
    }

    @Test func theDateIsNewAtMostOnceAnHourAndTheWidgetsLearnIt() async {
        await world.publish()
        world.now += 3599
        await world.publish()
        #expect(world.reloads == 1)
        world.now += 2
        await world.publish()
        #expect(world.saved?.savedAt == world.now)
        #expect(world.reloads == 2, "A widget would say a day after the first date that they are old")
    }

    @Test(arguments: [true, false]) func hiddenOrLockedNothingIsWorkedOutOrKept(isLocked: Bool) async {
        await world.publish()
        world.module.hidesBalances = !isLocked
        var asked = false
        await world.module.publish(isLocked: isLocked, language: "en") {
            asked = true
            return Fixtures.numbers()
        }
        #expect(!asked)
        #expect(world.saved?.content == .hidden)
        #expect(world.reloads == 2)
    }

    @Test func theChoiceStaysAndIsToldAtOnce() {
        var told = 0
        world.module.onChange = { told += 1 }
        world.module.hidesBalances = true
        #expect(told == 1)
        #expect(GlanceModule(folder: nil, defaults: world.defaults, reload: {}).hidesBalances)
    }

    @Test func numbersThatCannotBeWorkedOutLeaveTheOldOnes() async {
        await world.publish()
        await world.publish(nil)
        #expect(world.saved?.content == .shown(Fixtures.numbers()))
    }

    /// Log out, or hiding, while the numbers are on their way.
    @Test(arguments: [true, false]) func lateNumbersAreDropped(isLogout: Bool) async {
        await world.publish()
        await world.module.publish(isLocked: false, language: "en") {
            if isLogout { self.world.module.remove() } else { await self.world.publish(isLocked: true) }
            return Fixtures.numbers(total: "9")
        }
        #expect(self.world.saved?.content == (isLogout ? nil : .hidden))
    }

    @Test func hidingTakesTheNumbersOutAtOnce() async throws {
        await world.publish()
        try GlanceStore(folder: world.folder).markSeen(["Dining"])
        world.module.hide()
        #expect(world.saved?.content == .hidden)
        #expect(GlanceStore(folder: world.folder).seen().isEmpty, "The warnings name categories")
        #expect(world.reloads == 2)
    }

    /// Nothing that a widget shows has a date while balances are hidden.
    @Test func hiddenIsNotWrittenAgainForItsDate() async {
        await world.publish(isLocked: true)
        for _ in 0..<24 {
            world.now += 3601
            await world.publish(isLocked: true)
        }
        #expect(world.reloads == 1)
    }

    /// The button works in another process, so its file can come right after hiding.
    @Test(arguments: [true, false]) func aWarningNotedWhileHidingGoesAtTheNextChance(isStart: Bool) async throws {
        await world.publish(isLocked: true)
        try GlanceStore(folder: world.folder).markSeen(["Dining|near|1"])
        if isStart { world.module.hide() } else { await world.publish(isLocked: true) }
        #expect(GlanceStore(folder: world.folder).seen().isEmpty)
    }

    /// The bank is gone when the second one asks. The first one had its answer already.
    @Test func aRequestWithoutAnAnswerDoesNotDropAnotherOnes() async {
        await world.module.publish(isLocked: false, language: "en") {
            await self.world.publish(nil)
            return Fixtures.numbers(total: "9")
        }
        #expect(world.saved?.content == .shown(Fixtures.numbers(total: "9")))
    }

    @Test func anOlderAnswerDoesNotReplaceANewerOne() async {
        await world.module.publish(isLocked: false, language: "en") {
            await self.world.publish(Fixtures.numbers(total: "9"))
            return Fixtures.numbers(total: "1")
        }
        #expect(world.saved?.content == .shown(Fixtures.numbers(total: "9")))
    }

    @Test func aDamagedFileIsRemovedWhenBalancesAreHidden() async throws {
        await world.publish()
        let file = world.folder.appending(path: "Glance/glance.json")
        try Data(#"{"version":9,"total":"1234.56"}"#.utf8).write(to: file)
        world.module.hide()
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    /// The button of a widget that was not loaded again yet.
    @Test(arguments: [true, false]) func aWarningIsNotNotedAfterHidingOrALogOut(isLogout: Bool) async throws {
        await world.publish()
        if isLogout { world.module.remove() } else { world.module.hide() }
        try GlanceModule.markSeen(["Dining|near|1"], folder: world.folder)
        #expect(GlanceStore(folder: world.folder).seen().isEmpty)
        await world.publish()
        try GlanceModule.markSeen(["Dining|near|1"], folder: world.folder)
        #expect(GlanceStore(folder: world.folder).seen() == ["Dining|near|1"])
    }

    /// The folder can be written in, but not removed.
    @Test func numbersThatCannotBeRemovedAreHidden() async throws {
        await world.publish()
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: world.folder.path)
        defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: world.folder.path) }
        world.module.remove()
        #expect(world.saved?.content == .hidden)
    }

    @Test func logOutRemovesEverythingAndReloadsOnce() async {
        await world.publish()
        world.module.remove()
        world.module.remove()
        #expect(world.saved == nil)
        #expect(world.reloads == 2)
    }
}

struct AnswerTests {
    private let folder = Fixtures.folder()

    private func save(_ content: Glance.Content, language: String = "en") throws {
        try GlanceStore(folder: folder).write(Glance(savedAt: Fixtures.now, language: language, content: content))
    }

    @Test func theAnswerIsTheNumberInTheLanguageOfThePhone() throws {
        try save(.shown(Fixtures.numbers()))
        #expect(GlanceModule.balanceAnswer(folder: folder, now: Fixtures.now) == "Your total balance is €1,234.56.")
        #expect(GlanceModule.spendingAnswer(folder: folder, now: Fixtures.now) == "You have spent €40.00 this month.")
        // Arabic in the app and German on the phone: Siri has a German voice.
        try save(.shown(Fixtures.numbers()), language: "ar")
        let german = GlanceModule.balanceAnswer(folder: folder, now: Fixtures.now, locale: Locale(identifier: "de"))
        #expect(german.contains("Dein Gesamtguthaben"))
    }

    /// The rates are not live ones, and a report shows the currencies apart.
    @Test func aSumWithAnotherCurrencySaysSo() throws {
        let numbers = GlanceNumbers(
            total: Fixtures.money("5"), monthSpending: Fixtures.money("4"), budgets: nil, month: Fixtures.month,
            converted: [.monthSpending]
        )
        try save(.shown(numbers))
        #expect(!GlanceModule.balanceAnswer(folder: folder, now: Fixtures.now).contains("converted"))
        #expect(GlanceModule.spendingAnswer(folder: folder, now: Fixtures.now)
            == "You have spent €4.00 this month. Other currencies are converted with demo rates.")
    }

    @Test func hiddenEmptyAndUnknownSayWhatToDo() throws {
        #expect(GlanceModule.balanceAnswer(folder: Fixtures.folder(), now: Fixtures.now).contains("sign in first"))
        try save(.hidden)
        #expect(GlanceModule.balanceAnswer(folder: folder, now: Fixtures.now).contains("hidden"))
        try save(.shown(Fixtures.numbers()))
        let nextMonth = Fixtures.month.end.addingTimeInterval(60)
        #expect(GlanceModule.spendingAnswer(folder: folder, now: nextMonth).contains("not known"))
    }

    @Test func anOldAnswerSaysHowOld() throws {
        try save(.shown(Fixtures.numbers()))
        let answer = GlanceModule.balanceAnswer(folder: folder, now: Fixtures.now.addingTimeInterval(2 * 86400))
        #expect(answer.contains("That was on"))
    }

    @Test(arguments: ["en", "ar", "de"]) func everyTextIsTranslated(language: String) {
        let text = GlanceText(language)
        for key in [
            "glance.empty", "glance.hidden", "glance.warning", "glance.warning.reached", "glance.inline", "glance.old",
            "glance.seen.action", "glance.notKnown", "glance.budgets.none", "glance.setting.subtitle"
        ] {
            #expect(text(key) != key)
        }
    }
}
