/// The words the rules parser knows, in English and Arabic. Any other word means "not understood".
enum RulesVocabulary {
    static let categories: [String: [String]] = [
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
        "Income": "income|salary|earn|earned|دخل|مرتب|قبضت",
        "Transfer": "transfers|transfer|تحويلات|تحويل"
    ].mapValues { $0.split(separator: "|").map(String.init) }

    static let food = ["food", "اكل"]

    static let periods: [(SpendingPeriod, String)] = [
        (.thisMonth, "this month|الشهر ده|هذا الشهر|الشهر الحالي"),
        (.lastMonth, "last month|الشهر اللي فات|الشهر الماضي|الشهر السابق"),
        (.thisYear, "this year|السنه دي|هذا العام|هذه السنه"),
        (.lastDays(7), "last week|last 7 days|اخر اسبوع|اخر 7 ايام"),
        (.lastDays(30), "last 30 days|اخر 30 يوم"),
        (.month(1), "january|يناير"), (.month(2), "february|فبراير"), (.month(3), "march|مارس"),
        (.month(4), "april|ابريل"), (.month(5), "may|مايو"), (.month(6), "june|يونيو"),
        (.month(7), "july|يوليو"), (.month(8), "august|اغسطس"), (.month(9), "september|سبتمبر"),
        (.month(10), "october|اكتوبر"), (.month(11), "november|نوفمبر"), (.month(12), "december|ديسمبر")
    ]

    static let aggregates: [(SpendingAggregate, String)] = [
        (.total, "total|اجمالي|مجموع"),
        (.count, "how many|كام مره|عدد"),
        (.average, "average|on average|متوسط|في المتوسط"),
        (.largest, "largest|biggest|most expensive|اكبر|اغلي")
    ]

    /// At least one of these, or an aggregate, makes a text a spending question.
    static let intent = """
    how much|spend|spent|spending|cost|pay|paid|expenses|did i get|صرفت|دفعت|كلفتني|كلفني|مصاريف|مصروف|صرف
    """

    static let filler = """
    i|did|do|have|has|my|me|the|a|an|on|in|at|for|of|to|from|with|what|was|is|are|and|times|purchases|purchase|
    payments|payment|transactions|transaction|account|money|much|so far|
    كام|في|علي|ع|من|انا|هو|ايه|و|مره|عمليه|حساب|فلوس|بتاع|بتاعي
    """
}
