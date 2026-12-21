import Core
import Foundation
import SwiftData

enum AccountStoreFactory {
    /// The store is a cache: one that cannot be opened is deleted and started again. With no
    /// file (`url` nil), or if that fails too, it lives in memory and the app still works.
    static func make(url: URL?) throws -> AccountStore {
        guard let url else { return try inMemory() }
        do {
            return try open(ModelConfiguration(url: url))
        } catch {
            AppLogger.make(category: "accounts").error("The saved accounts could not be opened and were reset")
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: URL(filePath: url.path + suffix))
            }
            return try (try? open(ModelConfiguration(url: url))) ?? inMemory()
        }
    }

    private static func inMemory() throws -> AccountStore {
        try open(ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private static func open(_ configuration: ModelConfiguration) throws -> AccountStore {
        let container = try ModelContainer(
            for: Schema(versionedSchema: AccountsSchemaV1.self),
            migrationPlan: AccountsMigrationPlan.self,
            configurations: configuration
        )
        return AccountStore(modelContainer: container)
    }
}
