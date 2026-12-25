import DesignSystem
import SwiftUI

struct AccountsHomeView<Header: View, Action: View, Footer: View>: View {
    let viewModel: AccountsHomeViewModel
    let header: Header
    let action: Action
    let footer: Footer
    let actions: AccountsHomeActions

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                header
                AccountsContentView(viewModel: viewModel, action: action, onSelect: actions.onSelect)
                footer
            }
            .padding(DSSpacing.md)
        }
        .refreshable {
            await actions.onRefresh()
            await viewModel.load()
        }
        .background(DSColor.background)
        .task { await viewModel.load() }
        .task { await viewModel.watchConnectivity() }
    }
}
