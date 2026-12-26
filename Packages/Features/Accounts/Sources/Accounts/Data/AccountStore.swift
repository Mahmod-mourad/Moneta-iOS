import Core
import Foundation
import SwiftData

@Model
final class AccountRecord {
    #Unique<AccountRecord>([\.id])

    var id: String
    var name: String
    var kind: String
    /// Cents, so that the stored value is exact.
    var balanceMinor: Int64
    var currencyCode: String
    var position: Int

    init(account: Account, balanceMinor: Int64, position: Int) {
        id = account.id
        name = account.name
        kind = account.kind.rawValue
        self.balanceMinor = balanceMinor
        currencyCode = account.balance.currency.rawValue
        self.position = position
    }

    var account: Account? {
        guard let currency = Currency(rawValue: currencyCode) else { return nil }
        return Account(
            id: id,
            name: name,
            kind: AccountKind(rawValue: kind) ?? .other,
            balance: Money(minorUnits: balanceMinor, currency: currency)
        )
    }
}

/// One row, so that "the server has no accounts" differs from "never asked".
@Model
final class AccountsSyncRecord {
    var updatedAt: Date
    var isComplete: Bool = true

    init(updatedAt: Date, isComplete: Bool) {
        self.updatedAt = updatedAt
        self.isComplete = isComplete
    }
}

enum AccountsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [AccountRecord.self, AccountsSyncRecord.self] }
}

enum AccountsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [AccountsSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// The only code that touches the saved accounts. Records never leave this actor.
@ModelActor
actor AccountStore {
    /// Counted, because answers can arrive in another order than they were asked for.
    private var requests = 0
    private var newestSaved = 0

    /// The number of a request that starts now, for ``replace(with:request:)``.
    func startRequest() -> Int {
        requests += 1
        return requests
    }

    func snapshot() throws -> AccountsSnapshot? {
        guard let sync = try modelContext.fetch(FetchDescriptor<AccountsSyncRecord>()).first else { return nil }
        let records = try modelContext.fetch(FetchDescriptor<AccountRecord>(sortBy: [SortDescriptor(\.position)]))
        return AccountsSnapshot(
            accounts: records.compactMap(\.account), updatedAt: sync.updatedAt, isComplete: sync.isComplete
        )
    }

    /// The server's list replaces the saved one, so a closed account disappears. An account whose balance does not
    /// fit is left out, and the saved list says that it is not complete. Nothing changes when the answer to a later
    /// request is saved already: this one is from before that, and may be from before a transfer.
    func replace(with snapshot: AccountsSnapshot, request: Int) throws {
        guard request > newestSaved else { return }
        try removeEverything()
        var isComplete = snapshot.isComplete
        for (position, account) in snapshot.accounts.enumerated() {
            guard let minor = account.balance.minorUnits else {
                isComplete = false
                continue
            }
            modelContext.insert(AccountRecord(account: account, balanceMinor: minor, position: position))
        }
        modelContext.insert(AccountsSyncRecord(updatedAt: snapshot.updatedAt, isComplete: isComplete))
        try modelContext.save()
        newestSaved = request
    }

    /// Also refuses the answers that are still on their way.
    func erase() throws {
        try removeEverything()
        try modelContext.save()
        newestSaved = requests
    }

    private func removeEverything() throws {
        for record in try modelContext.fetch(FetchDescriptor<AccountRecord>()) { modelContext.delete(record) }
        for record in try modelContext.fetch(FetchDescriptor<AccountsSyncRecord>()) { modelContext.delete(record) }
    }
}
