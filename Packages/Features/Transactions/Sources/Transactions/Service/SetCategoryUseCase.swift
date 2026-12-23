import Core
import Foundation

/// Where an accepted category is kept.
protocol CategorySaving: Sendable {
    func setCategory(_ category: String, for transactionID: String) async throws
}

/// The person accepts a category for one transaction.
struct SetCategoryUseCase: Sendable {
    static let longestName = 40
    let repository: any CategorySaving

    /// Returns the name as it was saved.
    func execute(_ category: String, for transactionID: String) async throws -> String {
        let name = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= Self.longestName else { throw AppError.unknown }
        try await repository.setCategory(name, for: transactionID)
        return name
    }
}
