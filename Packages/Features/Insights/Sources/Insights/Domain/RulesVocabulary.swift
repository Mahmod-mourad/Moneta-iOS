/// The words the rules parser knows in one language. Any other word means "not understood".
///
/// German has a vocabulary of its own. With one list for all, "hat", "fur" and "MIT" were skipped as German
/// little words in an English question, and the answer was all spending.
struct RulesVocabulary {
    let categories: [String: String]
    /// Food is bought in shops and eaten in restaurants, so it stands for both categories.
    let food: String
    let periods: [(SpendingPeriod, String)]
    let aggregates: [(SpendingAggregate, String)]
    /// Words that ask about money going out.
    let spending: String
    /// "Paid" and "spent": words for spending that has happened, not for a kind of cost.
    let paid: String
    /// "I have", "money" and "account", which ask what is there and not what was paid, unless a word from `paid` or
    /// for income is there too. "How much money have I for expenses" is a balance or a budget.
    let having: String
    /// Questions about a balance, a budget, a debt or a city, made of words that are harmless one by one.
    let unsupported: String
    /// Everyday words that a model may turn into a category. A list, not a guess: any other unknown word,
    /// such as a shop or "yesterday", means the question is not understood.
    let topics: String
    let filler: String
    /// A shop's name is read only after one of these, with or without an article between them.
    let placeWords: String
    let articles: String
    /// The place words after which an account is where the money went. That is a transfer between the person's own
    /// accounts, and no spending answers it.
    let targetWords: String

    static let all = [englishAndArabic, german]

    /// Together, because people mix the two in one question and no word means something else in the other.
    static let englishAndArabic = RulesVocabulary(
        categories: [
            "Dining": "dining|restaurants|restaurant|coffee|eating out|مطاعم|مطعم|قهوه",
            "Groceries": "groceries|grocery|supermarket|بقاله|سوبر ماركت",
            "Transport": "transport|transportation|taxi|bus|مواصلات|تاكسي",
            "Shopping": "shopping|clothes|تسوق|مشتريات|لبس",
            "Rent": "rent|ايجار",
            "Utilities": "utilities|bills|electricity|فواتير|كهربا|كهرباء",
            "Health": "health|pharmacy|doctor|صحه|صيدليه|دكتور",
            "Entertainment": "entertainment|cinema|movies|ترفيه|سينما",
            "Subscriptions": "subscriptions|subscription|اشتراكات|اشتراك",
            "Travel": "travel|flights|سفر|طيران",
            "Income": "income|salary|wages|earn|earned|received|came in|did i get|was i paid|i was paid|دخل|مرتب|قبضت",
            "Transfer": "transfers|transfer|تحويلات|تحويل"
        ],
        food: "food|اكل",
        // "may" alone is a verb as well: "How much may the rent cost" is not about the month.
        periods: [
            (.thisMonth, "this month|الشهر ده|هذا الشهر|الشهر الحالي"),
            (.lastMonth, "last month|الشهر اللي فات|الشهر الماضي|الشهر السابق"),
            (.thisYear, "this year|السنه دي|هذا العام|هذه السنه"),
            (.lastDays(7), "last week|last 7 days|اخر اسبوع|اخر 7 ايام"),
            (.lastDays(30), "last 30 days|اخر 30 يوم"),
            (.month(1), "january|يناير"), (.month(2), "february|فبراير"), (.month(3), "march|مارس"),
            (.month(4), "april|ابريل"), (.month(5), "in may|for may|في may|مايو"), (.month(6), "june|يونيو"),
            (.month(7), "july|يوليو"), (.month(8), "august|اغسطس"), (.month(9), "september|سبتمبر"),
            (.month(10), "october|اكتوبر"), (.month(11), "november|نوفمبر"), (.month(12), "december|ديسمبر")
        ],
        aggregates: [
            (.total, "total|اجمالي|مجموع"),
            (.count, "how many|كام مره|عدد"),
            (.average, "average|on average|متوسط|في المتوسط"),
            (.largest, "largest|biggest|most expensive|اكبر|اغلي")
        ],
        spending: """
        spend|spending|cost|costs|pay|expenses|purchases|purchase|payments|payment|مصاريف|مصروف|صرف
        """,
        paid: """
        spent|paid|i spend|i pay|cost me|did the rent cost|did my rent cost|
        expenses did i have|payments did i have|purchases did i have|spending did i have|صرفت|دفعت|كلفتني|كلفني
        """,
        having: "have|money|account|فلوس|حساب",
        unsupported: """
        do i have|have to|have i to|to spend|to pay|paid to my|paid to me|في كام|
        is for spending|is for expenses|is for payments|is for payment|is for purchases|is for purchase
        """,
        topics: """
        flat|house|apartment|landlord|cafe|cafes|lunch|dinner|takeaway|train|trains|fuel|petrol|
        getting around|getting around town|medicine|medicines|dentist|film|films|concert|concerts|games|
        streaming|streaming services|membership|memberships|power|water|internet|electric|gas|
        trip|trips|holiday|holidays|hotel|hotels
        """,
        filler: """
        how much|    i|did|do|has|my|me|the|a|an|on|in|at|for|of|to|from|with|what|was|is|are|and|times|
        transactions|transaction|much|so far|
        كام|في|علي|ع|من|انا|هو|ايه|و|مره|عمليه|بتاع|بتاعي
        """,
        placeWords: "at|from|in|on|to|with|for|في|من|علي|ع|عند",
        articles: "the|my",
        targetWords: "to|for|on|علي|ع"
    )
}
