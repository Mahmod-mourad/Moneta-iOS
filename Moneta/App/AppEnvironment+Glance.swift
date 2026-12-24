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
        auth.onNoSession { [glance] in glance.remove() }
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
        let time = UIApplication.shared.beginBackgroundTask(withName: "glance")
        defer { if time != .invalid { UIApplication.shared.endBackgroundTask(time) } }
        let language = settings.locale.identifier
        await glance.publish(isLocked: auth.isAppLockOn, language: language) {
            await session.glanceNumbers(locale: Locale(identifier: language))
        }
    }

    /// UI tests write to the real shared folder only when they look at the real widgets.
    static func glanceFolder(for arguments: [String]) -> URL? {
        guard isUITesting(arguments), !arguments.contains("-sharedGlance") else {
            return GlanceModule.sharedFolder
        }
        return .temporaryDirectory.appending(path: "uitesting-glance")
    }
}

extension UserSession {
    /// Nil when the transactions cannot be read now. A number that would be too small is left out.
    func glanceNumbers(locale: Locale, now: Date = Date()) async -> GlanceNumbers? {
        guard let month = Calendar.current.dateInterval(of: .month, for: now),
              let history = try? await Self.reportHistory(accounts: accounts, transactions: transactions)(month.start)
        else { return nil }
        let uses = try? await budgets.use(inMonthOf: now)?.items
        return GlanceNumbers(
            total: await accounts.savedTotal(),
            monthSpending: ReportsModule.spending(in: month, of: history) { AccountsModule.convert($0, to: .eur) },
            budgets: uses?.map { use in
                GlanceBudget(
                    category: use.category, name: TransactionsModule.categoryName(use.category, locale: locale),
                    limit: use.limit, spent: use.spent, percent: use.percent,
                    level: use.isReached ? .reached : use.isNear ? .near : .fine
                )
            },
            month: month
        )
    }
}
