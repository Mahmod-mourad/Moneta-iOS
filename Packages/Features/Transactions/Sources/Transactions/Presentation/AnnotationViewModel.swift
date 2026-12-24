import Observation

/// The person's own part of one transaction: saving it and deciding when it was changed in two places.
@MainActor
@Observable
final class AnnotationViewModel {
    private(set) var problem: AnnotationProblem?
    private(set) var isBusy = false
    /// The last save or decision did not reach the phone's storage.
    var failed = false
    private let transactionID: String
    private let edit: EditAnnotationUseCase
    private let problems: AnnotationProblemUseCase

    init(transactionID: String, edit: EditAnnotationUseCase, problems: AnnotationProblemUseCase) {
        self.transactionID = transactionID
        self.edit = edit
        self.problems = problems
    }

    /// Run again whenever the transaction changes, which it does after a sync.
    func load() async {
        problem = try? await problems.find(for: transactionID)
    }

    /// True when it is saved. The list hears about it from the sync.
    func save(_ annotation: Annotation, from opened: Annotation) async -> Bool {
        await run { try await edit.execute(annotation, from: opened, for: transactionID) }
    }

    func decide(_ choice: AnnotationChoice) async {
        guard let problem else { return }
        _ = await run { try await problems.resolve(problem, for: transactionID, keeping: choice) }
        await load()
    }

    private func run(_ work: () async throws -> Void) async -> Bool {
        guard !isBusy else { return false }
        (isBusy, failed) = (true, false)
        defer { isBusy = false }
        do {
            try await work()
            return true
        } catch {
            failed = true
            return false
        }
    }
}
