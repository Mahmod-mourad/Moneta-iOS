import Core
import Foundation

/// An edit that needs the person: changed in two places, or refused.
struct AnnotationProblem: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case conflict(mine: Annotation, theirs: Annotation)
        case refused
    }

    let operationID: UUID
    let kind: Kind
}

enum AnnotationChoice: Sendable {
    case mine
    /// The server's copy. For a refused edit this drops it.
    case theirs
}

/// Where the person's own notes, tags and categories are kept.
protocol AnnotationsRepository: Sendable {
    /// The rows with what the person added, also what the server does not have yet.
    func annotated(_ rows: [Transaction]) async -> [Transaction]
    func current(for transactionID: String) async throws -> Annotation
    /// Returns once the edit is saved on the phone.
    func save(_ edit: AnnotationEdit, for transactionID: String) async throws
    func problem(for transactionID: String) async throws -> AnnotationProblem?
    func resolve(_ problem: AnnotationProblem, for transactionID: String, keeping choice: AnnotationChoice) async throws
}

/// Lays the newest notes, tags and categories over rows that are already on screen.
struct AnnotateRowsUseCase: Sendable {
    let repository: any AnnotationsRepository

    func execute(_ rows: [Transaction]) async -> [Transaction] {
        await repository.annotated(rows)
    }
}

/// What the person has to decide about one transaction, and what they decided.
struct AnnotationProblemUseCase: Sendable {
    let repository: any AnnotationsRepository

    func find(for transactionID: String) async throws -> AnnotationProblem? {
        try await repository.problem(for: transactionID)
    }

    func resolve(
        _ problem: AnnotationProblem, for transactionID: String, keeping choice: AnnotationChoice
    ) async throws {
        try await repository.resolve(problem, for: transactionID, keeping: choice)
    }
}

/// The person changes the note, the tags or the category of a transaction.
struct EditAnnotationUseCase: Sendable {
    let repository: any AnnotationsRepository

    func execute(_ new: Annotation, for transactionID: String) async throws {
        let old = try await repository.current(for: transactionID)
        let edit = AnnotationEdit(from: old, to: AnnotationRules.clean(new))
        guard !edit.isEmpty else { return }
        try await repository.save(edit, for: transactionID)
    }
}

/// The person accepts a category for one transaction.
struct SetCategoryUseCase: Sendable {
    static let longestName = 40
    let repository: any AnnotationsRepository

    func execute(_ category: String, for transactionID: String) async throws {
        let name = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= Self.longestName else { throw AppError.unknown }
        var annotation = try await repository.current(for: transactionID)
        annotation.category = name
        try await EditAnnotationUseCase(repository: repository).execute(annotation, for: transactionID)
    }
}
