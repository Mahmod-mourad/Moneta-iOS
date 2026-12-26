/// The baseline: a category from plain words in the merchant name or description.
enum KeywordCategorizer {
    private static let keywords: [String: String] = [
        "Groceries": "grocery|supermarket|market|mart|foods|سوبر ماركت|بقاله|خضار|هايبر",
        "Dining": "coffee|cafe|pizza|pizzeria|restaurant|burger|sushi|مطعم|كافيه|كشري|حلواني",
        "Transport": "uber|careem|taxi|metro|transit|fuel|parking|bolt|بنزين|مترو|اوبر|تاكسي",
        "Shopping": "store|outlet|fashion|amazon|ikea|electronics|ملابس|تسوق|معرض|محلات",
        "Rent": "rent|rental|landlord|lease|property|housing|ايجار|اسكان",
        "Utilities": "power|water|internet|gas|mobile|electric|bill|كهرباء|مياه|اتصالات|غاز|فاتوره",
        "Health": "pharmacy|clinic|dental|hospital|optics|doctor|صيدليه|عياده|مستشفى|معمل|دكتور",
        "Entertainment": "cinema|movies|games|concert|bowling|theme park|سينما|ملاهي|حفله|بلايستيشن",
        "Subscriptions": "netflix|spotify|icloud|membership|premium|subscription|adobe|اشتراك|انغامي",
        "Travel": "airlines|flight|hotel|airbnb|hostel|booking|طيران|فندق|رحله|سياحه",
        "Income": "salary|payroll|refund|dividend|bonus|invoice paid|مرتب|راتب|مكافاه|ارباح",
        "Transfer": "transfer|sent to|wire|p2p|standing order|تحويل|حواله|انستاباي"
    ]

    /// Nil when no word matches, or when two categories match equally well.
    static func category(for text: String) -> String? {
        let words = TextNormalizer.words(text)
        let scores = keywords.mapValues { list in
            list.split(separator: "|")
                .map { TextNormalizer.words(String($0)) }
                .filter { phrase in words.indices.contains { words[$0...].starts(with: phrase) } }
                .reduce(0) { $0 + $1.count }
        }
        guard let best = scores.values.max(), best > 0 else { return nil }
        let winners = scores.filter { $0.value == best }
        return winners.count == 1 ? winners.first?.key : nil
    }
}
