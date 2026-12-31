import Foundation
import Transfers

/// Every screen that can be pushed on a tab's stack. Typed, so a typo is a compile
/// error and deep links can be added later in one place.
enum Route: Hashable {
    case loadingSample
    case errorSample
    /// Reachable only in debug builds.
    case diagnostics
    case transaction(String)
    case ask
    case privacy
    case budgets
    /// With the server's name of its category.
    case budget(String)
    case budgetAlerts
    case reports
    case receipts
    /// From a push of the bank.
    case sentTransfer(TransferLink)
    /// From a shortcut: the newest transaction with this text in its editor.
    case noteOnNewest(String, id: UUID)
}
