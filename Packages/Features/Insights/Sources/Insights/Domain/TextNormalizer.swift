import Foundation

/// Makes spellings comparable: case, Arabic letter forms, digits and the article.
enum TextNormalizer {
    private static let letters: [Character: Character] = ["أ": "ا", "إ": "ا", "آ": "ا", "ى": "ي", "ة": "ه"]
    private static let prefixes = ["وال", "بال", "عال", "ال", "لل"]

    static func words(_ text: String) -> [String] {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return String(folded.map { letters[$0] ?? $0 })
            .split { !$0.isLetter && !$0.isNumber }
            .map { stripArticle(String($0)) }
    }

    private static func stripArticle(_ word: String) -> String {
        for prefix in prefixes where word.hasPrefix(prefix) && word.count >= prefix.count + 2 {
            return String(word.dropFirst(prefix.count))
        }
        return word
    }
}
