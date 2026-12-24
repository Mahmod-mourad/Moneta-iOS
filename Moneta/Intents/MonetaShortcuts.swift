import AppIntents
import Glance

/// Two questions and one action, ready in Spotlight, Siri and the Shortcuts app without any setup.
struct MonetaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: BalanceIntent(),
            phrases: ["Show my balance in \(.applicationName)", "What is my \(.applicationName) balance"],
            shortTitle: "intent.balance.title", systemImageName: "wallet.bifold"
        )
        AppShortcut(
            intent: MonthSpendingIntent(),
            phrases: [
                "How much have I spent this month in \(.applicationName)", "Show my spending in \(.applicationName)"
            ],
            shortTitle: "intent.spending.title", systemImageName: "chart.bar"
        )
        AppShortcut(
            intent: AddNoteIntent(),
            phrases: ["Add a note to my last transaction in \(.applicationName)"],
            shortTitle: "intent.note.title", systemImageName: "square.and.pencil"
        )
    }
}

/// Reads what the app last saved for widgets. The answer has a number in it, so the phone has to be unlocked by its
/// owner, and with hidden balances or the app lock there is no number to read (ADR 032).
struct BalanceIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.balance.title"
    static let description = IntentDescription("intent.balance.description")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: GlanceModule.balanceAnswer()))
    }
}

struct MonthSpendingIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.spending.title"
    static let description = IntentDescription("intent.spending.description")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: GlanceModule.spendingAnswer()))
    }
}

/// Opens the app with the text in the editor of the newest transaction. It waits behind the sign-in and the lock, and
/// the person sees which transaction it is before they save.
struct AddNoteIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.note.title"
    static let description = IntentDescription("intent.note.description")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication
    static let supportedModes: IntentModes = .foreground(.immediate)

    @Parameter(title: "intent.note.text", requestValueDialog: "intent.note.ask") var note: String

    @Dependency private var router: AppRouter

    @MainActor
    func perform() async throws -> some IntentResult {
        router.addNoteToNewest(note)
        return .result()
    }
}
