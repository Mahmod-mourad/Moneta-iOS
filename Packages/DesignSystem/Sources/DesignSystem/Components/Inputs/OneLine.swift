/// Keeps the text of a field that can grow on one line. There, Return adds a line break, and a paste may bring some.
enum OneLine {
    /// Whether Return was pressed, and not a text with line breaks pasted.
    static func isReturn(from old: String, to new: String) -> Bool {
        guard let lineBreak = new.firstIndex(where: \.isNewline) else { return false }
        let before = new[..<lineBreak]
        let after = new[new.index(after: lineBreak)...]
        return before.count + after.count <= old.count && old.hasPrefix(before) && old.hasSuffix(after)
    }

    static func joined(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
