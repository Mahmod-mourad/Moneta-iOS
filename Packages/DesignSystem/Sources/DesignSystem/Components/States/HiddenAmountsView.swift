import SwiftUI

/// Instead of a screen that would say nothing without its amounts, while the person hides balances.
public struct HiddenAmountsView: View {
    public init() {}

    public var body: some View {
        EmptyStateView(
            systemImage: "eye.slash", title: Text("amounts.hidden.title", bundle: .module),
            message: Text("amounts.hidden.message", bundle: .module)
        )
        .background(DSColor.background)
    }
}
