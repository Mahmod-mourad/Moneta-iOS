import DesignSystem
import SwiftUI

struct AccountsHomeView<Header: View, Footer: View>: View {
    let viewModel: AccountsHomeViewModel
    let header: Header
    let footer: Footer
    let onRefresh: () async -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                header
                AccountsContentView(viewModel: viewModel)
                footer
            }
            .padding(DSSpacing.md)
        }
        .refreshable {
            await onRefresh()
            await viewModel.load()
        }
        .background(DSColor.background)
        .task { await viewModel.load() }
        .task { await viewModel.watchConnectivity() }
    }
}
