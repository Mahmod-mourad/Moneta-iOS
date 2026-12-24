import Core
import Foundation
import SwiftData

enum TransactionStoreFactory {
    /// The store is a cache: one that cannot be opened is deleted and started again. With no
    /// file (`url` nil), or if that fails too, it lives in memory and the app still works.
    static func make(url: URL?) throws -> TransactionStore {
        guard let url else { return try inMemory() }
        do {
            return try open(ModelConfiguration(url: url))
        } catch {
            AppLogger.make(category: "transactions").error("The saved transactions could not be opened and were reset")
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: URL(filePath: url.path + suffix))
            }
            return try (try? open(ModelConfiguration(url: url))) ?? inMemory()
        }
    }

    private static func inMemory() throws -> TransactionStore {
        try open(ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private static func open(_ configuration: ModelConfiguration) throws -> TransactionStore {
        let container = try ModelContainer(
            for: Schema(versionedSchema: TransactionsSchemaV2.self),
            migrationPlan: TransactionsMigrationPlan.self,
            configurations: configuration
        )
        return TransactionStore(modelContainer: container)
    }
}
