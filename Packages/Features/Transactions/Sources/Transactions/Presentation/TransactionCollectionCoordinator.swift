import SwiftUI
import UIKit

/// Owns the data source and reports taps, scrolling near the end and pulls to refresh.
@MainActor
final class TransactionCollectionCoordinator: NSObject, UICollectionViewDelegate {
    typealias DataSource = UICollectionViewDiffableDataSource<Date, String>

    var parent: TransactionCollectionView
    private var dataSource: DataSource?
    private var content = CollectionContent.empty
    private var locale = Locale.current
    private var direction = LayoutDirection.leftToRight

    init(parent: TransactionCollectionView) {
        self.parent = parent
    }

    func attach(to view: UICollectionView) {
        view.delegate = self
        view.refreshControl = UIRefreshControl(frame: .zero, primaryAction: UIAction { [weak self, weak view] _ in
            Task {
                await self?.parent.onRefresh()
                view?.refreshControl?.endRefreshing()
            }
        })
        dataSource = makeDataSource(for: view)
    }

    func show(_ next: CollectionContent, locale: Locale, direction: LayoutDirection, in view: UICollectionView) {
        let restyled = locale != self.locale || direction != self.direction
        guard next != content || restyled else { return }
        let changed = next.sections.flatMap(\.ids).filter { id in
            content.rows[id] != nil && (restyled || content.rows[id] != next.rows[id])
        }
        let grouped = next.sections.first?.day != nil
        let wasGrouped = content.sections.first?.day != nil
        (content, self.locale, self.direction) = (next, locale, direction)
        if grouped != wasGrouped { view.collectionViewLayout = Self.layout(grouped: grouped) }
        var snapshot = NSDiffableDataSourceSnapshot<Date, String>()
        for section in next.sections {
            let key = section.day ?? .distantPast
            snapshot.appendSections([key])
            snapshot.appendItems(section.ids, toSection: key)
        }
        if !restyled { snapshot.reconfigureItems(changed) }
        // Headers are only rebuilt by a reload, and they must follow a language change.
        if restyled {
            dataSource?.applySnapshotUsingReloadData(snapshot)
        } else {
            dataSource?.apply(snapshot, animatingDifferences: false)
        }
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        if let id = dataSource?.itemIdentifier(for: indexPath) { parent.onSelect(id) }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        if let id = dataSource?.itemIdentifier(for: indexPath), content.isNearEnd(id) { parent.onNearEnd() }
    }

    private static func layout(grouped: Bool) -> UICollectionViewLayout {
        var configuration = UICollectionLayoutListConfiguration(appearance: .plain)
        configuration.headerMode = grouped ? .supplementary : .none
        configuration.backgroundColor = .clear
        return UICollectionViewCompositionalLayout.list(using: configuration)
    }

    private func makeDataSource(for view: UICollectionView) -> DataSource {
        let cell = UICollectionView.CellRegistration<UICollectionViewListCell, String> { [weak self] cell, _, id in
            self?.configure(cell, id: id)
        }
        let header = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] header, _, indexPath in
            self?.configure(header, section: indexPath.section)
        }
        let source = DataSource(collectionView: view) { view, indexPath, id in
            view.dequeueConfiguredReusableCell(using: cell, for: indexPath, item: id)
        }
        source.supplementaryViewProvider = { view, _, indexPath in
            view.dequeueConfiguredReusableSupplementary(using: header, for: indexPath)
        }
        return source
    }

    private func configure(_ cell: UICollectionViewListCell, id: String) {
        guard let row = content.rows[id] else { return }
        // A hosted view does not inherit the SwiftUI environment of the screen.
        cell.contentConfiguration = UIHostingConfiguration {
            TransactionRow(transaction: row)
                .environment(\.locale, locale)
                .environment(\.layoutDirection, direction)
        }
        cell.backgroundConfiguration = .clear()
        cell.accessibilityTraits = .button
    }

    private func configure(_ header: UICollectionViewListCell, section: Int) {
        guard content.sections.indices.contains(section), let day = content.sections[section].day else { return }
        var configuration = header.defaultContentConfiguration()
        configuration.text = day.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
        header.contentConfiguration = configuration
    }
}
