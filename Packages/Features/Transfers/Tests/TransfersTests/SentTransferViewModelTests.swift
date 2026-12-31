import Core
import Foundation
import Testing
@testable import Transfers

@MainActor
struct SentTransferViewModelTests {
    private let repository = FakeTransfersRepository()
    private let refreshed = Counter()

    private func makeModel(checks: Int = 3) -> SentTransferViewModel {
        let refreshed = refreshed
        let schedule = PollSchedule(delays: Array(repeating: .zero, count: checks))
        return SentTransferViewModel(
            id: "trf_00001", repository: repository,
            poll: PollTransferStatusUseCase(repository: repository, schedule: schedule, sleep: { _ in }),
            onBalancesChanged: { refreshed.bump() }
        )
    }

    /// The push comes when the money has moved, so Home has to load again too.
    @Test(arguments: [TransferStatus.completed, .failed])
    func aTransferThatEndedIsShownAndTheBalancesLoadAgain(status: TransferStatus) async {
        repository.set { $0.statuses = [.success(receipt("trf_00001", status))] }
        let model = makeModel()
        await model.load()
        #expect(model.state == .shown(receipt("trf_00001", status)))
        #expect(refreshed.times == 1)
        #expect(repository.snapshot.statusCalls == 1)
    }

    @Test func aPendingOneIsFollowedToItsEnd() async {
        repository.set {
            $0.statuses = [.success(receipt()), .success(receipt()), .success(receipt("trf_00001", .completed))]
        }
        let model = makeModel()
        await model.load()
        #expect(model.state == .shown(receipt("trf_00001", .completed)))
        #expect(model.notice == nil)
        #expect(refreshed.times == 1)
    }

    @Test func oneThatStaysPendingSaysSo() async {
        repository.set { $0.statuses = Array(repeating: .success(receipt()), count: 3) }
        let model = makeModel(checks: 2)
        await model.load()
        #expect(model.state == .shown(receipt()))
        #expect(model.notice == .stillPending)
        #expect(refreshed.times == 0)
    }

    @Test func aTransferOfSomebodyElseIsNotFound() async {
        repository.set { $0.statuses = [.failure(.rejected(.quoteUnusable))] }
        let model = makeModel()
        await model.load()
        #expect(model.state == .missing)
    }

    @Test func aFailureCanBeTriedAgain() async {
        repository.set { $0.statuses = [.failure(.notSent(.offline)), .success(receipt("trf_00001", .completed))] }
        let model = makeModel()
        await model.load()
        #expect(model.state == .failed)
        await model.load()
        #expect(model.state == .shown(receipt("trf_00001", .completed)))
    }

    @Test func aFailedRefreshKeepsWhatIsShown() async {
        repository.set { $0.statuses = [.success(receipt("trf_00001", .completed)), .failure(.notSent(.offline))] }
        let model = makeModel()
        await model.load()
        await model.load()
        #expect(model.state == .shown(receipt("trf_00001", .completed)))
        #expect(model.notice == .statusUnavailable)
    }
}
