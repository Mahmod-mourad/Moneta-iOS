import Foundation

/// Makes spellings comparable: case, Arabic letter forms, vowel marks, digits and the article.
enum TextNormalizer {
    private static let letters: [Character: Character] = ["أ": "ا", "إ": "ا", "آ": "ا", "ى": "ي", "ة": "ه"]
    private static let prefixes = ["وال", "بال", "عال", "ال", "لل"]

    static func words(_ text: String) -> [String] {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return String(withoutMarks(folded).map { letters[$0] ?? digit($0) ?? $0 })
            .split { !$0.isLetter && !$0.isNumber }
            .map { stripArticle(String($0)) }
    }

    /// The folding keeps Arabic vowel marks, and the keyboard adds some by itself, as in "يومًا". A line that
    /// stretches a word ("إيـجار") is no letter of it either.
    private static func withoutMarks(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            $0.properties.generalCategory != .nonspacingMark && $0 != "\u{0640}"
        }))
    }

    /// An Arabic keyboard types ٧ where the vocabulary has 7.
    private static func digit(_ character: Character) -> Character? {
        guard character.unicodeScalars.first?.properties.numericType == .decimal,
              let value = character.wholeNumberValue else { return nil }
        return Character(String(value))
    }

    private static func stripArticle(_ word: String) -> String {
        for prefix in prefixes where word.hasPrefix(prefix) && word.count >= prefix.count + 2 {
            return String(word.dropFirst(prefix.count))
        }
        return word
    }
}
