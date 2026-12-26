import Core
import Foundation
import SwiftData

/// The server's copy of one budget. An unsent change is not here but in the sync queue.
@Model
final class BudgetRecord {
    #Unique<BudgetRecord>([\.category])

    var category: String
    /// Nil when it was removed. The version is still needed to set a new one.
    var limitMinor: Int64?
    var currency: String
    var warnAt: Int
    var version: Int
    var isReadable: Bool

    init(_ copy: ServerBudget) {
        category = copy.category
        limitMinor = copy.budget?.limit.minorUnits
        currency = copy.budget?.limit.currency.rawValue ?? ""
        warnAt = copy.budget?.warnAt ?? 0
        version = copy.version
        isReadable = copy.isReadable
    }

    var copy: ServerBudget {
        let limit = limitMinor.flatMap { minor in
            Currency(rawValue: currency).map { Money(minorUnits: minor, currency: $0) }
        }
        return ServerBudget(
            category: category, budget: limit.map { Budget(category: category, limit: $0, warnAt: warnAt) },
            version: version, isReadable: isReadable
        )
    }
}

/// There is one once the server's list was read. Without it, no budgets means "not known" and not "none".
@Model
final class BudgetsRead {
    init() {}
}

/// A budget as the server last had it.
struct ServerBudget: Equatable, Sendable {
    let category: String
    /// Nil when there is none, or none any more.
    let budget: Budget?
    /// 0 when there never was one.
    let version: Int
    /// False when the server has one that this app does not understand.
    var isReadable = true
}

enum BudgetsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [BudgetRecord.self, BudgetsRead.self] }
}

enum BudgetsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [BudgetsSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

@ModelActor
actor BudgetStore {
    /// How often a sent change was saved. A list that was asked for before the last one is too old to keep.
    private(set) var saves = 0

    /// A cache of what the server has: one that cannot be opened is deleted and read again.
    static func open(url: URL?) throws -> BudgetStore {
        guard let url else { return try open(ModelConfiguration(isStoredInMemoryOnly: true)) }
        do {
            return try open(ModelConfiguration(url: url))
        } catch {
            AppLogger.make(category: "budgets").error("The saved budgets could not be opened and were reset")
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: URL(filePath: url.path + suffix))
            }
            return try (try? open(ModelConfiguration(url: url)))
                ?? open(ModelConfiguration(isStoredInMemoryOnly: true))
        }
    }

    private static func open(_ configuration: ModelConfiguration) throws -> BudgetStore {
        BudgetStore(modelContainer: try ModelContainer(
            for: Schema(versionedSchema: BudgetsSchemaV1.self), migrationPlan: BudgetsMigrationPlan.self,
            configurations: configuration
        ))
    }

    func all() throws -> [ServerBudget] {
        try modelContext.fetch(FetchDescriptor<BudgetRecord>(sortBy: [SortDescriptor(\.category)])).map(\.copy)
    }

    func copy(of category: String) throws -> ServerBudget {
        try all().first { $0.category == category } ?? ServerBudget(category: category, budget: nil, version: 0)
    }

    func save(_ copy: ServerBudget) throws {
        modelContext.insert(BudgetRecord(copy))
        try modelContext.save()
        saves += 1
    }

    func wasRead() throws -> Bool { try modelContext.fetchCount(FetchDescriptor<BudgetsRead>()) > 0 }

    /// The server's whole list. What it does not know any more is dropped.
    ///
    /// - Parameter seen: `saves` when the list was asked for. False when something was sent since then: the list may
    ///   not have it yet, and nothing is changed.
    func replace(with copies: [ServerBudget], askedAt seen: Int) throws -> Bool {
        guard seen == saves else { return false }
        let known = Set(copies.map(\.category))
        for record in try modelContext.fetch(FetchDescriptor<BudgetRecord>()) where !known.contains(record.category) {
            modelContext.delete(record)
        }
        for copy in copies { modelContext.insert(BudgetRecord(copy)) }
        if try !wasRead() { modelContext.insert(BudgetsRead()) }
        try modelContext.save()
        return true
    }

    func erase() throws {
        try modelContext.delete(model: BudgetRecord.self)
        try modelContext.delete(model: BudgetsRead.self)
        try modelContext.save()
    }
}
