import Foundation
import Synchronization
import Testing
@testable import Transfers

final class PollTransferStatusUseCaseTests: Sendable {
    let repository = FakeTransfersRepository()
    let waited = Waits()

    final class Waits: Sendable {
        private let list = Mutex<[Duration]>([])
        func add(_ delay: Duration) { list.withLock { $0.append(delay) } }
        var all: [Duration] { list.withLock { $0 } }
    }

    private func useCase(delays: [Duration] = [.seconds(1), .seconds(2), .seconds(3)]) -> PollTransferStatusUseCase {
        let waited = waited
        return PollTransferStatusUseCase(
            repository: repository, schedule: PollSchedule(delays: delays)
        ) { delay in waited.add(delay) }
    }

    @Test func stopsAsSoonAsTheServerSettlesIt() async throws {
        repository.set { $0.statuses = [.success(receipt()), .success(receipt("trf_00001", .completed))] }
        let result = try await useCase().execute(receipt()) { _ in }
        #expect(result.status == .completed)
        #expect(repository.snapshot.statusCalls == 2)
        #expect(waited.all == [.seconds(1), .seconds(2)])
    }

    @Test func reportsEachChangeButNotARepeat() async throws {
        let updates = Mutex<[TransferStatus]>([])
        repository.set {
            $0.statuses = [.success(receipt()), .success(receipt("trf_00001", .failed))]
        }
        _ = try await useCase().execute(receipt()) { next in updates.withLock { $0.append(next.status) } }
        #expect(updates.withLock { $0 } == [.failed])
    }

    @Test func aFailedCheckIsSkippedAndTheNextOneWorks() async throws {
        repository.set {
            $0.statuses = [
                .failure(.unknownOutcome),
                .failure(.notSent(.offline)),
                .success(receipt("trf_00001", .completed))
            ]
        }
        #expect(try await useCase().execute(receipt()) { _ in }.status == .completed)
    }

    @Test func givesBackTheLastKnownStateWhenTheScheduleRunsOut() async throws {
        repository.set { $0.statuses = [.success(receipt()), .success(receipt()), .success(receipt())] }
        let result = try await useCase().execute(receipt()) { _ in }
        #expect(result.status == .pending)
        #expect(repository.snapshot.statusCalls == 3)
    }

    @Test func cancellingWhileWaitingStopsBeforeAnotherRequest() async {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let sleeper = PollTransferStatusUseCase(repository: repository, schedule: .standard) { _ in
            signal.yield()
            // Only the cancellation can end this wait, however slow the machine is.
            try await Task.sleep(for: .seconds(600))
        }
        let task = Task { try await sleeper.execute(receipt()) { _ in } }
        // It has reached its first wait. Now leave the screen.
        for await _ in started { break }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(repository.snapshot.statusCalls == 0)
    }

    @Test func cancellingBetweenChecksStopsTheNextOne() async {
        let calls = Mutex(0)
        let useCase = PollTransferStatusUseCase(
            repository: repository, schedule: PollSchedule(delays: Array(repeating: .seconds(1), count: 50))
        ) { _ in
            calls.withLock { $0 += 1 }
            await Task.yield()
        }
        repository.set { $0.statuses = Array(repeating: .success(receipt()), count: 50) }
        let task = Task { try await useCase.execute(receipt()) { _ in } }
        while calls.withLock({ $0 }) < 3 { await Task.yield() }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        let seen = repository.snapshot.statusCalls
        for _ in 0 ..< 20 { await Task.yield() }
        #expect(repository.snapshot.statusCalls == seen)
        #expect(seen < 50)
    }
}
