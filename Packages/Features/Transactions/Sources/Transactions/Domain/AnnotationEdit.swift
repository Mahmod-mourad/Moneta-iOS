import Foundation

/// One edit, kept as what changed and not as the result, so that it can be joined with a change made elsewhere.
struct AnnotationEdit: Codable, Equatable, Sendable {
    struct NoteChange: Codable, Equatable, Sendable {
        /// What the person saw when they wrote the new text.
        let from: String
        let to: String
    }

    struct CategoryChange: Codable, Equatable, Sendable {
        /// Nil goes back to the bank's category.
        let to: String?
    }

    var note: NoteChange?
    var addedTags: [String] = []
    var removedTags: [String] = []
    var category: CategoryChange?

    init(from old: Annotation, to new: Annotation) {
        if old.note != new.note { note = NoteChange(from: old.note, to: new.note) }
        // Also a tag that is only written in another way, such as "Work" for "work".
        addedTags = new.tags.filter { !old.tags.contains($0) }
        removedTags = old.tags.filter { !AnnotationRules.contains(new.tags, $0) }
        if old.category != new.category { category = CategoryChange(to: new.category) }
    }

    /// Several edits of one transaction as one, oldest first.
    init(joining edits: [AnnotationEdit]) {
        for edit in edits {
            if let next = edit.note { note = NoteChange(from: note?.from ?? next.from, to: next.to) }
            if let next = edit.category { category = next }
            let (added, removed) = (addedTags, removedTags)
            addedTags = added
                .filter { !AnnotationRules.contains(edit.removedTags + edit.addedTags, $0) } + edit.addedTags
            removedTags = removed.filter { !AnnotationRules.contains(edit.addedTags, $0) } + edit.removedTags
        }
        if let note, note.from == note.to { self.note = nil }
    }

    var isEmpty: Bool { note == nil && addedTags.isEmpty && removedTags.isEmpty && category == nil }

    /// What the person sees while the edit is on its way. Also "my version" when there is a conflict.
    func applied(to annotation: Annotation) -> Annotation {
        var result = annotation
        if let note { result.note = note.to }
        if let category { result.category = category.to }
        result.tags = Array(mergedTags(with: annotation.tags).suffix(AnnotationRules.mostTags))
        return result
    }

    private func mergedTags(with tags: [String]) -> [String] {
        tags.filter { !AnnotationRules.contains(removedTags, $0) }
            .map { tag in addedTags.first { AnnotationRules.contains([tag], $0) } ?? tag }
            + addedTags.filter { !AnnotationRules.contains(tags, $0) }
    }
}

/// Joining an edit with the server's copy, which may have changed since the person saw it.
extension AnnotationEdit {
    enum Merge: Equatable {
        case send(Annotation)
        /// An earlier try got through and only its answer was lost, or the same change was made elsewhere.
        case alreadyThere
        case needsDecision
    }

    /// The category is one choice from a list, so the last one wins. Tags are joined, because adding one says nothing
    /// about the others. A note that was rewritten in two places is the person's own text, and either one could
    /// be lost for good, so they are asked. So they are when joined tags do not fit.
    func merged(into server: Annotation) -> Merge {
        if hasNoteConflict(with: server) || hasTagConflict(with: server) { return .needsDecision }
        let result = applied(to: server)
        return result == server ? .alreadyThere : .send(result)
    }

    /// The same edit once the person chose their own version: based on what the server has now.
    func keepingMine(over server: Annotation) -> AnnotationEdit {
        AnnotationEdit(from: server, to: applied(to: server))
    }

    /// The parts of the edit that nobody else touched. The rest stays as the server has it.
    func keepingTheirs(over server: Annotation) -> AnnotationEdit {
        var result = self
        if hasNoteConflict(with: server) { result.note = nil }
        if hasTagConflict(with: server) { (result.addedTags, result.removedTags) = ([], []) }
        return AnnotationEdit(from: server, to: result.applied(to: server))
    }

    private func hasNoteConflict(with server: Annotation) -> Bool {
        guard let note else { return false }
        return server.note != note.from && server.note != note.to
    }

    private func hasTagConflict(with server: Annotation) -> Bool {
        !addedTags.isEmpty && mergedTags(with: server.tags).count > AnnotationRules.mostTags
    }
}
