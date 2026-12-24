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
    /// Requests are numbered, so that an older one never replaces the numbers of a newer one.
    private var requests = 0
    private var newestSaved = 0

    init(store: GlanceStore, now: @escaping () -> Date, reload: @escaping () -> Void) {
        self.store = store
        self.now = now
        self.reload = reload
    }

    /// - Parameter numbers: Asked only when they may be shown. Nil when they cannot be worked out now, and then the
    ///   saved ones stay.
    func publish(isHidden: Bool, language: String, numbers: () async -> GlanceNumbers?) async {
        if isHidden {
            generation += 1
            return save(.hidden, language: language)
        }
        requests += 1
        let (mine, started) = (requests, generation)
        guard let found = await numbers(), started == generation, mine > newestSaved else { return }
        newestSaved = mine
        save(.shown(found), language: language)
    }

    /// Takes the numbers out at once. Always asks the widgets to load again: the app may have been stopped between
    /// writing the file and asking, the last time.
    func hide() {
        generation += 1
        // Also when they are hidden already: a widget's button works in another process, and may have come later.
        store.forgetSeen()
        guard let old = store.read() else {
            // A damaged file, or one of another version, may still have numbers in it.
            try? store.remove()
            return
        }
        if old.content != .hidden, !write(Glance(savedAt: now(), language: old.language, content: .hidden)) {
            // Old numbers must not stay when the person wants them hidden.
            try? store.remove()
        }
        reload()
    }

    func remove() {
        generation += 1
        let old = store.read()
        let hadFiles = store.hasFiles
        do {
            try store.remove()
        } catch {
            AppLogger.make(category: "glance").error("What widgets show could not be removed")
            // The next best thing. It is tried again at the next start.
            store.forgetSeen()
            if let old { write(Glance(savedAt: now(), language: old.language, content: .hidden)) }
        }
        if hadFiles { reload() }
    }

    private func save(_ content: Glance.Content, language: String) {
        if content == .hidden { store.forgetSeen() }
        let new = Glance(savedAt: now(), language: language, content: content)
        let old = store.read()
        let isSame = old?.content == new.content && old?.language == language
        // Nothing that is shown has a date while balances are hidden.
        if isSame, content == .hidden { return }
        if isSame, let old, (0..<Self.refreshAge).contains(new.savedAt.timeIntervalSince(old.savedAt)) { return }
        guard write(new) else {
            // Old numbers must not stay when the person wants them hidden.
            if content == .hidden { remove() }
            return
        }
        // Also for the date alone, which is written at most once an hour: a widget worked out in advance when its numbers
        // become old, from the date it had then.
        reload()
    }

    @discardableResult
    private func write(_ glance: Glance) -> Bool {
        do {
            try store.write(glance)
            return true
        } catch {
            AppLogger.make(category: "glance").error("What widgets show could not be saved")
            return false
        }
    }
}
