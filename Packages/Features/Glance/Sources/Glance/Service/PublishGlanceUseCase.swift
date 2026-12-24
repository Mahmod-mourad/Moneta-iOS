import Core
import Foundation

/// Saves what widgets may show, and asks them to load again only when it is different.
///
/// The system gives a widget a limited number of reloads a day, so asking after every sync would use them up.
@MainActor
final class PublishGlanceUseCase {
    /// How old saved numbers may get before they are written again just for their date.
    static let refreshAge: TimeInterval = 3600

    private let store: GlanceStore
    private let now: () -> Date
    private let reload: () -> Void
    /// Goes up when the person leaves or hides their balances, so that numbers that were on their way are dropped.
    private var generation = 0

    init(store: GlanceStore, now: @escaping () -> Date, reload: @escaping () -> Void) {
        self.store = store
        self.now = now
        self.reload = reload
    }

    /// - Parameter numbers: Asked only when they may be shown. Nil when they cannot be worked out now, and then the
    ///   saved ones stay.
    func publish(isHidden: Bool, language: String, numbers: () async -> GlanceNumbers?) async {
        generation += 1
        let mine = generation
        if isHidden { return save(.hidden, language: language) }
        guard let found = await numbers(), mine == generation else { return }
        save(.shown(found), language: language)
    }

    func remove() {
        generation += 1
        let wasThere = store.read() != nil
        do {
            try store.remove()
        } catch {
            AppLogger.make(category: "glance").error("What widgets show could not be removed")
        }
        if wasThere { reload() }
    }

    private func save(_ content: Glance.Content, language: String) {
        let new = Glance(savedAt: now(), language: language, content: content)
        let old = store.read()
        let isSame = old?.content == new.content && old?.language == language
        if isSame, let old, (0..<Self.refreshAge).contains(new.savedAt.timeIntervalSince(old.savedAt)) { return }
        do {
            try store.write(new)
            // The date alone matters only to a widget that already says that it is old.
            let wasOld = old.map { new.savedAt.timeIntervalSince($0.savedAt) >= GlanceTimeline.maximumAge } ?? true
            if !isSame || wasOld { reload() }
        } catch {
            AppLogger.make(category: "glance").error("What widgets show could not be saved")
            // Old numbers must not stay when the person wants them hidden.
            if content == .hidden { remove() }
        }
    }
}
