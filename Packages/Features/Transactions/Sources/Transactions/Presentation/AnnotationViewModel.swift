import Observation

/// The person's own part of one transaction: saving it and deciding when it was changed in two places.
@MainActor
@Observable
final class AnnotationViewModel {
    private(set) var problem: AnnotationProblem?
    /// The other version changed while the person was choosing, so they are asked again.
    private(set) var changedAgain = false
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
        let latest = try? await problems.find(for: transactionID)
        if case let .conflict(_, before) = problem?.kind, case let .conflict(_, now) = latest?.kind {
            if before != now { changedAgain = true }
        } else {
            changedAgain = false
        }
        problem = latest
    }

    /// True when it is saved. The list hears about it from the sync.
    func save(_ annotation: Annotation, from opened: Annotation) async -> Bool {
        await run { try await edit.execute(annotation, from: opened, for: transactionID) }
    }

    func decide(_ choice: AnnotationChoice) async {
        guard let problem else { return }
        _ = await run { changedAgain = try await !problems.resolve(problem, for: transactionID, keeping: choice) }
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
