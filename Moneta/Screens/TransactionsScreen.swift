import DesignSystem
import SwiftUI

/// Placeholder Transactions: the empty state, until module 3 adds real data.
struct TransactionsScreen: View {
    var body: some View {
        EmptyStateView(
            systemImage: "tray",
            title: Text("transactions.empty.title"),
            message: Text("transactions.empty.message"),
            action: DSAction(title: Text("transactions.empty.action")) {}
        )
        .background(DSColor.background)
    }
}

#Preview("Transactions: EN light") { NavigationStack { TransactionsScreen() }.dsPreview(.englishLight) }
#Preview("Transactions: AR dark") { NavigationStack { TransactionsScreen() }.dsPreview(.arabicDark) }
