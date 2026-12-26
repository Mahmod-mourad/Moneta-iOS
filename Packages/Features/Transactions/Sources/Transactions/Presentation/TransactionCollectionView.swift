import DesignSystem
import SwiftUI
import UIKit

/// The long list in UIKit: a diffable data source and recycled cells that host the SwiftUI row.
/// ADR 011 has the reason and the measurements against the SwiftUI `List`.
struct TransactionCollectionView: UIViewRepresentable {
    let content: CollectionContent
    let onSelect: (String) -> Void
    let onNearEnd: () -> Void
    let onRetry: () -> Void
    let onRefresh: () async -> Void

    func makeCoordinator() -> TransactionCollectionCoordinator {
        TransactionCollectionCoordinator(parent: self)
    }

    func makeUIView(context: Context) -> UICollectionView {
        let coordinator = context.coordinator
        let layout = UICollectionViewCompositionalLayout { index, environment in
            MainActor.assumeIsolated { coordinator.layoutSection(index, environment: environment) }
        }
        let view = UICollectionView(frame: .zero, collectionViewLayout: layout)
        view.backgroundColor = .clear
        coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ view: UICollectionView, context: Context) {
        let isRightToLeft = context.environment.layoutDirection == .rightToLeft
        view.semanticContentAttribute = isRightToLeft ? .forceRightToLeft : .forceLeftToRight
        context.coordinator.parent = self
        context.coordinator.show(
            content, style: CellStyle(
                locale: context.environment.locale, direction: context.environment.layoutDirection,
                hidesAmounts: context.environment.hidesAmounts
            )
        )
    }
}
