import Core
import Foundation
import Observation

/// State for the export part of the Privacy screen.
@MainActor
@Observable
final class ExportViewModel {
    enum State: Equatable {
        case idle, preparing, failed
        case ready(ExportResult)
    }

    private(set) var state: State = .idle
    private let useCase: ExportDataUseCase
    /// Goes up when the person leaves, so that an export that is still running is thrown away.
    private var round = 0

    init(export: ExportDataUseCase) { useCase = export }

    func export(locale: Locale) async {
        guard state != .preparing else { return }
        state = .preparing
        let current = round
        do {
            let prepared = try await useCase.prepare(locale: locale)
            guard current == round else { return }
            state = .ready(try useCase.save(prepared))
        } catch {
            guard current == round else { return }
            // The kind of error only: a file error can name a path.
            AppLogger.make(category: "privacy").error("The export could not be made")
            state = .failed
        }
    }

    /// Removes the files. Called when the person leaves the screen or logs out.
    func discard() {
        round += 1
        state = .idle
        useCase.discard()
    }
}
