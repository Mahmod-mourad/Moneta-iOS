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
        "Income": "income|salary|wages|earn|earned|received|came in|did i get|دخل|مرتب|قبضت",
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

    /// Words that ask about money going out.
    static let spending = """
    spend|spent|spending|cost|costs|pay|paid|expenses|purchases|purchase|payments|payment|
    صرفت|دفعت|كلفتني|كلفني|مصاريف|مصروف|صرف
    """

    /// Questions about a balance or a debt, made of words that are harmless one by one.
    static let unsupported = "do i have|have to"

    /// Everyday words that a model may turn into a category. A list, not a guess: any other unknown word,
    /// such as a shop or "yesterday", means the question is not understood.
    static let topics = """
    flat|house|apartment|landlord|cafe|cafes|lunch|dinner|takeaway|train|trains|fuel|petrol|
    getting around|getting around town|medicine|medicines|dentist|film|films|concert|concerts|games|
    streaming|streaming services|membership|memberships|power|water|internet|electric|gas|
    trip|trips|holiday|holidays|hotel|hotels
    """

    static let filler = """
    how much|    i|did|do|have|has|my|me|the|a|an|on|in|at|for|of|to|from|with|what|was|is|are|and|times|
    transactions|transaction|account|money|much|so far|
    كام|في|علي|ع|من|انا|هو|ايه|و|مره|عمليه|حساب|فلوس|بتاع|بتاعي
    """

    /// A shop's name is read only after one of these.
    static let placeWords = "at|from|in|on|to|with|for|في|من|علي|ع|عند"

    /// Exceptions, comparisons and dates the rules refuse. A shop or account called one of these is ignored.
    static let reserved = """
    except|excluding|exclude|without|but|not|no|minus|apart|besides|other|than|or|only|
    over|under|above|below|more|less|between|before|after|since|until|till|around|about|
    yesterday|today|tonight|tomorrow|morning|evening|night|weekend|day|days|week|weeks|month|months|
    quarter|q1|q2|q3|q4|year|years|hour|hours|last|next|past|previous|ago|christmas|ramadan|easter|summer|winter|
    monday|tuesday|wednesday|thursday|friday|saturday|sunday|
    غير|ماعدا|عدا|الا|بدون|بس|او|اكتر|اكثر|اقل|فوق|تحت|بين|قبل|بعد|لحد|حوالي|
    امبارح|النهارده|اليوم|بكره|يوم|ايام|اسبوع|اسابيع|شهر|شهور|سنه|سنين|عام|رمضان|العيد|الصيف|الشتا|
    السبت|الاحد|الاتنين|الاثنين|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه
    """
}
