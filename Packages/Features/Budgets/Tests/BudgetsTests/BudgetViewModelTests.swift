import Core
import Foundation
import Sync
import Testing
@testable import Budgets

@MainActor
struct BudgetViewModelTests {
    let budgets = FakeBudgets([budget("Dining"), budget("Rent")])
    let spending = FakeSpending()
    let center = FakeAlertCenter()

    private func list(statuses: AsyncStream<SyncStatus> = AsyncStream { $0.finish() }) -> BudgetsViewModel {
        BudgetsViewModel(
            load: LoadBudgetsUseCase(
                repository: budgets, spending: spending.source, convert: convert,
                now: { moment("2026-12-15T12:00:00Z") }, calendar: { calendar() }
            ),
            dropRefused: DropRefusedBudgetUseCase(repository: budgets)
        ) { statuses }
    }

    private func editor(_ budget: Budget? = nil, locale: Locale = Locale(identifier: "en")) -> BudgetEditorViewModel {
        BudgetEditorViewModel(
            budget: budget, categories: ["Health", "Travel"], locale: locale,
            save: SaveBudgetUseCase(repository: budgets), remove: RemoveBudgetUseCase(repository: budgets)
        )
    }

    /// The first save is still being written when the wheel stops at the last time.
    @Test func theLastChoiceIsTheOneThatIsKept() async {
        let memory = SlowMemory()
        let model = AlertsViewModel(manage: ManageAlertsUseCase(memory: memory, center: center)) {}
        async let first: Void = model.set(\.quietHours.start, to: 1320)
        while await memory.started < 1 { await Task.yield() }
        async let second: Void = model.set(\.quietHours.start, to: 1335)
        async let third: Void = model.set(\.quietHours.start, to: 1350)
        for _ in 0..<200 { await Task.yield() }
        await memory.finishFirst()
        _ = await (first, second, third)
        #expect(await memory.settings().quietHours.start == 1350)
        #expect(model.settings.quietHours.start == 1350)
    }

    @Test func onlyCategoriesWithoutABudgetAreOffered() async {
        let list = list()
        await list.load()
        #expect(list.freeCategories.count == BudgetRules.categories.count - 2)
        #expect(!list.freeCategories.contains("Rent"))
    }

    @Test func aFailedLoadKeepsWhatWasThere() async {
        let list = list()
        spending.setBroken(true)
        await list.load()
        #expect(list.failure == .offline)
        #expect(list.overview == nil)
        spending.setBroken(false)
        await list.load()
        #expect(list.failure == nil)
        spending.setBroken(true)
        await list.load()
        #expect(list.failure == .offline)
        #expect(list.overview?.items.count == 2)
    }

    @Test func aSyncThatEndedLoadsAgain() async {
        let (stream, continuation) = AsyncStream<SyncStatus>.makeStream()
        let list = list(statuses: stream)
        continuation.yield(SyncStatus(phase: .syncing))
        continuation.yield(SyncStatus(phase: .idle))
        continuation.yield(SyncStatus(phase: .idle))
        continuation.finish()
        await list.watchSync()
        #expect(spending.reads == 1)
    }

    @Test func droppingARefusedChangeLoadsAgain() async {
        budgets.put(SavedBudget(budget: budget("Dining", "5.00"), state: .refused))
        let list = list()
        await list.load()
        #expect(list.overview?.states["Dining"] == .refused)
        await list.dropChange(of: "Dining")
        #expect(list.overview?["Dining"] == nil)
    }

    @Test func theEditorSaysWhatIsWrongUntilItIsTypedAgain() async throws {
        let editor = editor()
        #expect(await editor.save() == false)
        #expect(editor.issue == .missing)
        #expect(editor.failedAttempts == 1)
        editor.limitText = "٢٥٠٫٥"
        #expect(editor.issue == nil)
        #expect(await editor.save())
        #expect(try await budgets.all().contains { $0.budget == budget("Health", "250.50") })
    }

    @Test func theEditorOpensWithTheBudgetAsItIs() async throws {
        let editor = editor(budget("Rent", "1250.50", .aed, warnAt: 72))
        #expect(editor.limitText == "1250.50")
        #expect((editor.category, editor.currency, editor.warnAt) == ("Rent", .aed, 72))
        #expect(!editor.isNew)
        #expect(await editor.remove())
        #expect(try await budgets.all().map(\.budget.category) == ["Dining"])
    }

    @Test(arguments: [("de", "1250,50"), ("en", "1250.50")])
    func theLimitIsWrittenAsInTheRestOfTheApp(language: String, text: String) async throws {
        let editor = editor(budget("Rent", "1250.50"), locale: Locale(identifier: language))
        #expect(editor.limitText == text)
        #expect(await editor.save())
        #expect(try await budgets.all().contains { $0.budget == budget("Rent", "1250.50") })
    }

    @Test func aSaveThatFailsSaysSoAndCanBeRepeated() async {
        let editor = editor()
        editor.limitText = "10"
        budgets.setBroken(true)
        #expect(await editor.save() == false)
        #expect(editor.failed)
        budgets.setBroken(false)
        #expect(await editor.save())
        #expect(!editor.failed)
    }

    @Test func alertsAreAskedForOnlyByTheButton() async {
        center.set(.notAsked, answer: .denied)
        var changes = 0
        let alerts = AlertsViewModel(
            manage: ManageAlertsUseCase(memory: AlertFile(url: nil), center: center)
        ) { changes += 1 }
        #expect(alerts.permission == nil)
        await alerts.load()
        #expect(alerts.permission == .notAsked)
        #expect(center.questions == 0)
        await alerts.turnOn()
        #expect(alerts.permission == .denied)
        #expect((center.questions, changes) == (1, 1))
    }

    @Test func aChoiceThatCannotBeSavedMovesBack() async throws {
        let folder = URL.temporaryDirectory.appending(path: "no-folder-\(UUID().uuidString)")
        try Data().write(to: folder)
        let file = AlertFile(url: folder.appending(path: "alerts.json"))
        let alerts = AlertsViewModel(manage: ManageAlertsUseCase(memory: file, center: center)) {}
        await alerts.set(\.isNearOn, to: false)
        #expect(alerts.saveFailed)
        #expect(alerts.settings.isNearOn)
    }
}

struct BudgetWordsTests {
    private let words = BudgetWords { category, locale in "\(category)-\(locale.identifier)" }

    @Test(arguments: ["en", "ar", "de"])
    func aNotificationNamesTheCategoryAndNoAmount(language: String) {
        let locale = Locale(identifier: language)
        for kind in [BudgetAlert.Kind.near, .reached] {
            let alert = BudgetAlert(category: "Rent", month: "2026-12", kind: kind)
            let message = words.alert(alert, progress("873.21", of: "1000.00"), locale: locale)
            #expect(message.title.contains("Rent-\(language)"))
            #expect(!message.body.contains("%@"))
            #expect(!message.body.contains("budgets."))
            #expect(!(message.title + message.body).contains("873"))
            #expect(message.category == "Rent")
        }
    }

    @Test func theFirstAlertSaysHowMuchInPercent() {
        let alert = BudgetAlert(category: "Rent", month: "2026-12", kind: .near)
        let message = words.alert(alert, progress("87.99"), locale: Locale(identifier: "en"))
        #expect(message.body == "You have spent 87% of your limit for December.")
    }
}

/// The first save takes until it is let go, and everything after it is quick.
private actor SlowMemory: AlertMemory {
    private var saved = AlertSettings()
    private(set) var started = 0
    private var isFirstDone = false

    func finishFirst() { isFirstDone = true }
    func settings() async -> AlertSettings { saved }
    func save(_ settings: AlertSettings) async throws {
        started += 1
        if started == 1 { while !isFirstDone { await Task.yield() } }
        saved = settings
    }

    func known() async -> Set<BudgetAlert> { [] }
    func remember(_ alerts: Set<BudgetAlert>) async throws {}
}
