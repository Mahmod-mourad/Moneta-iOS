import DesignSystem
import SwiftUI

/// Says that something about this transaction is not on the server yet. Nothing when it is.
struct SyncMarker: View {
    let state: AnnotationSyncState

    var body: some View {
        switch state {
        case .synced: EmptyView()
        case .pending: label("transactions.sync.pending", "clock")
        case .needsAttention: label("transactions.sync.problem", "exclamationmark.bubble")
        }
    }

    private func label(_ key: LocalizedStringKey, _ systemImage: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.xs) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(key, bundle: .module)
        }
        .font(DSFont.caption)
        .foregroundStyle(DSColor.textPrimary)
        .accessibilityElement(children: .combine)
    }
}
