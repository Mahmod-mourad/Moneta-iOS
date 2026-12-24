import Foundation
import Testing
@testable import Transactions

@MainActor
struct AnnotationViewModelTests {
    let repository = FakeAnnotations()

    private func viewModel() -> AnnotationViewModel {
        AnnotationViewModel(
            transactionID: "a", edit: EditAnnotationUseCase(repository: repository),
            problems: AnnotationProblemUseCase(repository: repository)
        )
    }

    @Test func savesACleanedEdit() async throws {
        #expect(await viewModel().save(Annotation(note: " Lunch "), from: Annotation()))
        #expect(try await repository.current(for: "a").note == "Lunch")
    }

    /// The editor stays open then, with the text still in it.
    @Test func aSaveThatFailsSaysSoAndCanBeRepeated() async {
        let viewModel = viewModel()
        repository.state.withLock { $0.isBroken = true }
        #expect(await viewModel.save(Annotation(note: "Lunch"), from: Annotation()) == false)
        #expect(viewModel.failed)
        repository.state.withLock { $0.isBroken = false }
        #expect(await viewModel.save(Annotation(note: "Lunch"), from: Annotation()))
        #expect(!viewModel.failed)
        #expect(viewModel.failures == 1)
        repository.state.withLock { $0.isBroken = true }
        _ = await viewModel.save(Annotation(note: "Lunch 2"), from: Annotation())
        #expect(viewModel.failures == 2, "The second failure is not said aloud")
    }

    @Test func aDecisionIsPassedOnAndTheQuestionGoesAway() async {
        let viewModel = viewModel()
        await viewModel.decide(.mine)
        repository.state.withLock { $0.problem = AnnotationProblem(operationIDs: [UUID()], kind: .refused) }
        await viewModel.load()
        #expect(viewModel.problem?.kind == .refused)
        await viewModel.decide(.theirs)
        #expect(viewModel.problem == nil)
        #expect(repository.state.withLock { $0.choices } == [.theirs])
    }

    @Test func whenTheOtherVersionChangedTheQuestionStaysAndSaysSo() async {
        let viewModel = viewModel()
        repository.state.withLock {
            $0.problem = AnnotationProblem(operationIDs: [UUID()], kind: .conflict(
                mine: Annotation(note: "Mine"), theirs: Annotation(note: "Theirs 1")
            ))
            $0.isOutdated = true
        }
        await viewModel.load()
        await viewModel.decide(.mine)
        #expect(viewModel.changedAgain)
        #expect(viewModel.newVersions == 1)
        #expect(viewModel.problem != nil)
        await viewModel.decide(.mine)
        #expect(viewModel.newVersions == 2, "The same answer again is not said aloud")
        repository.state.withLock { $0.isOutdated = false }
        await viewModel.decide(.mine)
        #expect(!viewModel.changedAgain)
        #expect(viewModel.problem == nil)
    }

    /// A sync brings in a newer version while the question is on screen.
    @Test func aQuestionThatChangesOnScreenSaysSo() async {
        let viewModel = viewModel()
        for note in ["Theirs 1", "Theirs 1", "Theirs 2"] {
            #expect(!viewModel.changedAgain)
            repository.state.withLock {
                $0.problem = AnnotationProblem(operationIDs: [UUID()], kind: .conflict(
                    mine: Annotation(note: "Mine"), theirs: Annotation(note: note)
                ))
            }
            await viewModel.load()
        }
        #expect(viewModel.changedAgain)
        await viewModel.load()
        #expect(viewModel.changedAgain, "The next sync took the message away")
        #expect(viewModel.newVersions == 1, "Said again without a newer version")
    }
}
