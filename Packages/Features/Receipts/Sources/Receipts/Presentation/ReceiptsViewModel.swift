import Core
import CoreGraphics
import Foundation
import Observation
import Sync

/// The kept receipts of one person. One instance serves every screen, so a deleted one is gone everywhere.
@MainActor
@Observable
final class ReceiptsViewModel {
    /// Nil until they were read, or when that failed.
    private(set) var receipts: [Receipt]?
    private(set) var hasFailed = false
    /// A change did not work. Goes up so that it can be said again.
    private(set) var failedChanges = 0
    var showsChangeProblem = false
    private let repository: any ReceiptsRepository
    private let find: FindMatchesUseCase
    private let statuses: @Sendable () async -> AsyncStream<SyncStatus>

    init(
        repository: any ReceiptsRepository, find: FindMatchesUseCase,
        statuses: @escaping @Sendable () async -> AsyncStream<SyncStatus> = { AsyncStream { $0.finish() } }
    ) {
        self.repository = repository
        self.find = find
        self.statuses = statuses
    }

    var waiting: [Receipt] { receipts?.filter { $0.transactionID == nil } ?? [] }
    var linked: [Receipt] { receipts?.filter { $0.transactionID != nil } ?? [] }

    func receipts(of transactionID: String) -> [Receipt] {
        receipts?.filter { $0.transactionID == transactionID } ?? []
    }

    func load() async {
        do {
            receipts = try await repository.all()
            hasFailed = false
        } catch {
            AppLogger.make(category: "receipts").error("The receipts could not be read")
            hasFailed = true
        }
    }

    /// Reads again after every sync, which may have brought receipts from another phone.
    func follow() async {
        for await status in await statuses() where status.phase != .syncing { await load() }
    }

    /// Nil when the file is gone or damaged.
    func image(_ id: UUID, pixels: Int) async -> CGImage? {
        try? await repository.image(id, pixels: pixels)
    }

    /// Nil when the transactions cannot be read now.
    func matches(for receipt: Receipt) async -> [ReceiptMatch]? { try? await find.execute(receipt.details) }

    func link(_ id: UUID, to transactionID: String?) async -> Bool {
        await change { try await $0.link(id, to: transactionID) }
    }

    func delete(_ id: UUID) async -> Bool { await change { try await $0.delete(id) } }

    func erase() async {
        await repository.erase()
        receipts = []
    }

    private func change(_ work: (any ReceiptsRepository) async throws -> Void) async -> Bool {
        do {
            try await work(repository)
        } catch AppError.notFound {
            // Deleted from another screen. The list below shows it.
        } catch {
            AppLogger.make(category: "receipts").error("A receipt could not be changed")
            failedChanges += 1
            showsChangeProblem = true
            return false
        }
        await load()
        return true
    }
}
