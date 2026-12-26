import Core
import Foundation
import Observation

/// From choosing a picture to the review.
@MainActor
@Observable
final class AddReceiptViewModel {
    enum Phase {
        case choosing
        case reading
        case review(ReviewViewModel)
    }

    /// The phase without what is in it, to notice when it changes.
    enum Stage: Equatable { case choosing, reading, review(isEmpty: Bool) }

    var stage: Stage {
        switch phase {
        case .choosing: .choosing
        case .reading: .reading
        case let .review(review): .review(isEmpty: review.draft.reading.isEmpty)
        }
    }

    enum Problem: Equatable {
        /// The picture cannot be opened.
        case image
        /// Anything else, such as a photo that is still in iCloud.
        case other
    }

    private(set) var phase: Phase = .choosing
    private(set) var problem: Problem?
    private(set) var failures = 0
    private var work: Task<Void, Never>?
    private let read: ReadReceiptUseCase
    private let review: (ReceiptDraft) -> ReviewViewModel

    init(read: ReadReceiptUseCase, review: @escaping (ReceiptDraft) -> ReviewViewModel) {
        self.read = read
        self.review = review
    }

    /// - Parameter load: Gets the picture. It may be slow, so it is part of what can be cancelled.
    func start(_ load: @escaping @Sendable () async throws -> Data) {
        work?.cancel()
        problem = nil
        phase = .reading
        work = Task { [read] in
            do {
                let draft = try await read.execute(try await load())
                guard !Task.isCancelled else { return }
                phase = .review(review(draft))
            } catch {
                // The person cancelled or chose another picture, and the screen has moved on.
                guard !Task.isCancelled else { return }
                AppLogger.make(category: "receipts").error("A picture could not be read")
                problem = error as? ReceiptProblem == .unreadableImage ? .image : .other
                failures += 1
                phase = .choosing
            }
        }
    }

    /// Back to choosing. A result that is on its way is dropped.
    func cancel() {
        work?.cancel()
        work = nil
        phase = .choosing
    }

    /// For tests.
    func finish() async { await work?.value }
}
