import Foundation

/// What the person added to a transaction. The bank's own row is never changed.
struct Annotation: Equatable, Hashable, Sendable {
    var note = ""
    var tags: [String] = []
    /// Nil means the bank's category.
    var category: String?

    /// With `text` on a line under the note.
    func adding(note text: String?) -> Annotation {
        guard let text, !text.isEmpty else { return self }
        var new = self
        new.note = note.isEmpty ? text : "\(note)\n\(text)"
        // Cleaned here and not only when it is saved, so that the person sees what will be saved.
        return AnnotationRules.clean(new)
    }
}

/// The server's copy, with the version that a change has to name.
struct ServerAnnotation: Equatable, Sendable {
    static let untouched = ServerAnnotation(annotation: Annotation(), version: 0)

    let annotation: Annotation
    let version: Int
}

/// Where the person's changes to a transaction are.
enum AnnotationSyncState: Hashable, Sendable {
    /// The server has everything.
    case synced
    case pending
    /// Changed in two places, or refused by the server.
    case needsAttention
}

/// The limits of the server, applied before anything is saved, so that an edit is not refused later.
enum AnnotationRules {
    static let longestNote = 500
    static let mostTags = 10
    static let longestTag = 24

    /// Trims, drops characters that are invisible or turn text around, and cuts what is too long.
    static func clean(_ annotation: Annotation) -> Annotation {
        var tags: [String] = []
        for tag in annotation.tags.map({ cleanTag($0) }) where !tag.isEmpty && !contains(tags, tag) {
            tags.append(tag)
        }
        return Annotation(
            note: cut(printable(annotation.note, keepsLines: true), to: longestNote),
            tags: Array(tags.prefix(mostTags)),
            category: annotation.category
        )
    }

    static func cleanTag(_ tag: String) -> String {
        cut(printable(tag, keepsLines: false), to: longestTag)
    }

    /// "Work" and "work" are one tag.
    static func contains(_ tags: [String], _ tag: String) -> Bool {
        tags.contains { $0.lowercased() == tag.lowercased() }
    }

    private static func printable(_ text: String, keepsLines: Bool) -> String {
        let lines = text.replacing("\r\n", with: "\n")
        let scalars = lines.unicodeScalars.filter { scalar in
            if scalar == "\n" { return keepsLines }
            return scalar.properties.generalCategory != .control && !turnsText(scalar)
        }
        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Marks that make text read in another direction than it is stored in.
    private static func turnsText(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: true
        default: false
        }
    }

    /// The server counts code points. Whole characters are dropped, so an emoji is never cut in half.
    private static func cut(_ text: String, to limit: Int) -> String {
        var text = text
        while text.unicodeScalars.count > limit { text.removeLast() }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
