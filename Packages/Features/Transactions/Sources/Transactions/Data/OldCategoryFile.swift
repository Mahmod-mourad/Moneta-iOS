import Core
import Foundation
import Sync

/// Before there was a sync, accepted categories were kept in a file on this phone (ADR 019). They become edits like
/// any other, once, and the file goes away.
actor OldCategoryFile {
    private let url: URL?
    private var isDone = false

    init(url: URL?) {
        self.url = url
    }

    /// The file is removed only after its categories are saved. If the app stops in between, they are added twice,
    /// which changes nothing.
    func move(to add: ([SyncEdit]) async throws -> Void) async {
        guard !isDone, let url, FileManager.default.fileExists(atPath: url.path) else { return }
        // Set first: this actor can be entered again while the edits are being saved.
        isDone = true
        do {
            let data = try Data(contentsOf: url)
            let old = try JSONDecoder().decode([String: String].self, from: data)
            let edits = try old.sorted { $0.key < $1.key }.map { id, category in
                try SyncedAnnotationsRepository.queued(
                    AnnotationEdit(from: Annotation(), to: Annotation(category: category)), for: id
                )
            }
            if !edits.isEmpty { try await add(edits) }
            try FileManager.default.removeItem(at: url)
        } catch is DecodingError {
            // Trying again would not help. The file stays, and goes with the person's folder at log out.
            AppLogger.make(category: "transactions").error("The accepted categories are damaged")
        } catch {
            // On a locked phone it cannot be read yet, so it is tried again.
            isDone = false
            AppLogger.make(category: "transactions").error("The accepted categories could not be moved yet")
        }
    }

    func erase() {
        isDone = true
        if let url { try? FileManager.default.removeItem(at: url) }
    }
}
