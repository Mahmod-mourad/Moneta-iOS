import Core
import DesignSystem
import Foundation
import MonetaNetworking
import SwiftUI
import Sync

/// A kept receipt as the export of the person's data sees it. The picture is not part of it.
public struct SavedReceipt: Sendable {
    public let transactionID: String?
    public let merchant: String
    public let total: Money?
    public let date: Date?
    public let addedAt: Date
}

/// The public entry point of the Receipts feature. One instance serves one signed-in person.
///
/// Pictures are read on the phone and never leave it. The shop, the total, the day and the transaction are synced. Nothing here can move money or change what the bank booked.
@MainActor
public final class ReceiptsModule {
    private let repository: any ReceiptsRepository
    private let list: ReceiptsViewModel
    private let flow: AddReceiptFlow

    /// - Parameters:
    ///   - folder: The person's folder. Without one nothing can be added, and the person is told.
    ///   - sync: Sends what the receipts say. Its file is deleted with the engine, not here.
    ///   - transactions: The person's transactions from a date on.
    public init(
        client: APIClient, folder: URL?, sync: SyncEngine,
        transactions: @escaping @Sendable (Date) async throws -> [ReceiptTransaction]
    ) {
        let local = LocalReceiptsRepository(folder: folder)
        sync.register(ReceiptParticipant(client: client, local: local))
        let repository = SyncedReceiptsRepository(local: local, sync: sync)
        self.repository = repository
        Task { await repository.sendWhatWasMissed() }
        let find = FindMatchesUseCase(transactions: transactions, calendar: .receipts, now: { Date() })
        list = ReceiptsViewModel(repository: repository, find: find) {
            await sync.statuses(of: ReceiptParticipant.name)
        }
        flow = AddReceiptFlow(
            read: ReadReceiptUseCase(
                images: ImagePreparer(), recognizer: VisionTextRecognizer(),
                parser: ReceiptParser(calendar: .receipts), now: { Date() }
            ),
            find: find, save: SaveReceiptUseCase(repository: repository, now: { Date() })
        )
    }

    /// The button that leads to all receipts.
    public func makeEntry(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text("receipts.title", bundle: .module) } icon: { Image(systemName: "doc.text.viewfinder") }
        }
        .accessibilityIdentifier("receipts.entry")
    }

    /// Every receipt, those without a transaction first.
    ///
    /// `hint` gets the shop and the transaction that the person chose, and may offer a category for it.
    public func makeList(
        @ViewBuilder hint: @escaping (String, ReceiptTransaction) -> some View
    ) -> some View {
        ReceiptsView(viewModel: list, flow: flow) { AnyView(hint($0, $1)) }
    }

    /// The receipts of one transaction, for under its details.
    public func makeSection(for transaction: ReceiptTransaction) -> some View {
        ReceiptSection(viewModel: list, flow: flow, transaction: transaction).id(transaction.id)
    }

    /// What the person kept, for the export of their data.
    public func saved() async throws -> [SavedReceipt] {
        try await repository.all().map {
            SavedReceipt(
                transactionID: $0.transactionID, merchant: $0.details.merchant, total: $0.details.total,
                date: $0.details.day?.date(in: .receipts), addedAt: $0.addedAt
            )
        }
    }

    /// Removes the pictures and what was read from them, before the person's folder is deleted.
    public func erase() async { await list.erase() }
}

extension Calendar {
    /// Receipts print Gregorian dates, whatever calendar the phone shows.
    static var receipts: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        // It lives as long as the session, and the phone may travel meanwhile.
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }
}

/// Makes the view models of the sheet that adds a receipt.
@MainActor
struct AddReceiptFlow {
    let read: ReadReceiptUseCase
    let find: FindMatchesUseCase
    let save: SaveReceiptUseCase

    func start(for transaction: ReceiptTransaction?, locale: Locale) -> AddReceiptViewModel {
        AddReceiptViewModel(read: read) { [find, save] draft in
            ReviewViewModel(draft: draft, for: transaction, locale: locale, find: find, save: save)
        }
    }
}
