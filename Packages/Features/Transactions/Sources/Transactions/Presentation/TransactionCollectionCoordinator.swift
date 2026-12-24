import SwiftUI
import UIKit

/// Owns the data source and reports taps, scrolling near the end and pulls to refresh.
@MainActor
final class TransactionCollectionCoordinator: NSObject, UICollectionViewDelegate {
    typealias DataSource = UICollectionViewDiffableDataSource<CollectionContent.SectionID, String>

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

    func show(_ next: CollectionContent, locale: Locale, direction: LayoutDirection) {
        let restyled = locale != self.locale || direction != self.direction
        guard next != content || restyled else { return }
        // Rows that changed, and every notice and footer, which are drawn from state outside the row.
        let kept = Set(content.sections.flatMap(\.ids))
        let changed = next.sections.flatMap(\.ids).filter { id in
            kept.contains(id) && (next.rows[id] == nil || content.rows[id] != next.rows[id])
        }
        (content, self.locale, self.direction) = (next, locale, direction)
        var snapshot = NSDiffableDataSourceSnapshot<CollectionContent.SectionID, String>()
        for section in next.sections {
            snapshot.appendSections([section.id])
            snapshot.appendItems(section.ids, toSection: section.id)
        }
        // Headers are only rebuilt by a reload, and they must follow a language change.
        if restyled {
            dataSource?.applySnapshotUsingReloadData(snapshot)
        } else {
            snapshot.reconfigureItems(changed)
            dataSource?.apply(snapshot, animatingDifferences: false)
        }
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let item = dataSource?.itemIdentifier(for: indexPath) else { return }
        if let id = content.transactionToOpen(item) { parent.onSelect(id) }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        shouldSelectItemAt indexPath: IndexPath
    ) -> Bool {
        dataSource?.itemIdentifier(for: indexPath).map { content.transactionToOpen($0) != nil } ?? false
    }

    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        if let id = dataSource?.itemIdentifier(for: indexPath), content.isNearEnd(id) { parent.onNearEnd() }
    }

    func layoutSection(_ index: Int, environment: any NSCollectionLayoutEnvironment) -> NSCollectionLayoutSection {
        var configuration = UICollectionLayoutListConfiguration(appearance: .plain)
        configuration.backgroundColor = .clear
        configuration.showsSeparators = dataSource?.sectionIdentifier(for: index).map { id in
            if case .notices = id { return false }
            return id != .footer
        } ?? true
        if case .day = dataSource?.sectionIdentifier(for: index) { configuration.headerMode = .supplementary }
        return NSCollectionLayoutSection.list(using: configuration, layoutEnvironment: environment)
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
        // A hosted view does not inherit the SwiftUI environment of the screen.
        let (locale, direction) = (locale, direction)
        cell.backgroundConfiguration = .clear()
        if let row = content.rows[id] {
            cell.contentConfiguration = UIHostingConfiguration {
                TransactionRow(transaction: row).environment(\.locale, locale).environment(\.layoutDirection, direction)
            }
            cell.accessibilityTraits = .button
        } else if let notice = content.notices[id] {
            cell.contentConfiguration = UIHostingConfiguration {
                NoticeBanner(notice: notice).environment(\.locale, locale).environment(\.layoutDirection, direction)
            }
            cell.accessibilityTraits = content.transactionToOpen(id) == nil ? .staticText : .button
        } else if let footer = content.footer {
            let retry = parent.onRetry
            cell.contentConfiguration = UIHostingConfiguration {
                TransactionFooterView(footer: footer, onRetry: retry)
                    .environment(\.locale, locale)
                    .environment(\.layoutDirection, direction)
            }
        }
    }

    private func configure(_ header: UICollectionViewListCell, section: Int) {
        guard case let .day(day) = dataSource?.sectionIdentifier(for: section) else { return }
        var configuration = header.defaultContentConfiguration()
        configuration.text = day.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
        header.contentConfiguration = configuration
    }
}
