import Accounts
import Budgets
import Core
import Foundation
import Glance
import Reports
import Transactions
import UIKit

/// What widgets, Siri and Shortcuts get to see.
extension AppEnvironment {
    /// Everything that changes what may be shown, apart from new numbers.
    func watchGlance() {
        glance.onChange = { [weak self] in Task { await self?.publishGlance() } }
        // The app may have been stopped in the middle of a log out.
        auth.onNoSession { [glance, removeAlerts] in
            glance.remove()
            removeAlerts()
        }
        auth.onLockChanged { [weak self] in
            guard let self else { return }
            if auth.isAppLockOn { glance.hide() }
            Task { await self.publishGlance() }
        }
        // The app may have been killed right after one of them was turned on.
        if glance.hidesBalances || auth.isAppLockOn { glance.hide() }
    }

    /// Works the numbers out and saves them. The system may stop the app soon after it was left, so it is asked for time.
    func publishGlance() async {
        guard let session, !isSessionClosed else { return }
        let language = settings.locale.identifier
        let work = Task {
            // It may have ended before this task started. If it ends later, the numbers are dropped by `remove`.
            guard session.user == self.session?.user, !isSessionClosed else { return }
            await glance.publish(isLocked: auth.isAppLockOn, language: language) {
                await session.glanceNumbers(locale: Locale(identifier: language))
            }
        }
        let time = BackgroundTime(name: "glance") { work.cancel() }
        await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
        time.end()
    }

    /// UI tests write to the real shared folder only when they look at the real widgets.
    static func glanceFolder(for arguments: [String]) -> URL? {
        guard isUITesting(arguments), !arguments.contains("-sharedGlance") else {
            return GlanceModule.sharedFolder
        }
        return .temporaryDirectory.appending(path: "uitesting-glance")
    }
}

/// Some seconds from the system after the app was left. When they are over the work is cancelled, and they are given
/// back at once: an app that keeps them is stopped.
@MainActor
private final class BackgroundTime {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(name: String, onExpiry: @escaping @MainActor () -> Void) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            onExpiry()
            self?.end()
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

extension UserSession {
    /// Nil when the bank could not be reached, also when there are saved rows: written again with the date of today, old
    /// numbers would look new. What was published before stays, with its own date. A number that would be too small is
    /// left out.
    ///
    /// - Parameter timeZone: The month is always a Gregorian one, as for budgets and reports.
    func glanceNumbers(locale: Locale, now: Date = Date(), timeZone: TimeZone = .current) async -> GlanceNumbers? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let month = calendar.dateInterval(of: .month, for: now),
              let history = try? await Self.reportHistory(accounts: accounts, transactions: transactions)(month.start),
              !history.isStale
        else { return nil }
        let budgetUses = try? await budgets.use(inMonthOf: now)
        // A cancelled question is not an answer, and rows that became old in between are none either.
        guard !Task.isCancelled, budgetUses?.isStale != true else { return nil }
        let uses = budgetUses?.items
        let total = await accounts.savedTotal()
        let spending = ReportsModule.spending(in: month, of: history) { AccountsModule.convert($0, to: .eur) }
        var converted: Set<GlanceNumbers.Sum> = []
        if total?.isConverted == true { converted.insert(.total) }
        if spending?.isConverted == true { converted.insert(.monthSpending) }
        return GlanceNumbers(
            total: total?.amount, monthSpending: spending?.amount,
            budgets: uses?.map { use in
                GlanceBudget(
                    category: use.category, name: TransactionsModule.categoryName(use.category, locale: locale),
                    limit: use.limit, spent: use.spent, percent: use.percent,
                    level: use.isReached ? .reached : use.isNear ? .near : .fine
                )
            },
            month: month, converted: converted
        )
    }
}
