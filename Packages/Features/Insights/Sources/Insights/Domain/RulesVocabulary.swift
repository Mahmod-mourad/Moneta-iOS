/// The words the rules parser knows, in English, Arabic and German. Any other word means "not understood".
enum RulesVocabulary {
    static let categories: [String: [String]] = [
        "Dining": "dining|restaurants|restaurant|coffee|eating out|مطاعم|مطعم|قهوه|essen gehen|kaffee",
        "Groceries": "groceries|grocery|supermarket|بقاله|سوبر ماركت|lebensmittel|supermarkt",
        "Transport": "transport|transportation|taxi|bus|مواصلات|تاكسي|verkehr|fahrkarten",
        "Shopping": "shopping|clothes|تسوق|مشتريات|لبس|kleidung",
        "Rent": "rent|ايجار|miete",
        "Utilities": "utilities|bills|electricity|فواتير|كهربا|كهرباء|nebenkosten|rechnungen|strom",
        "Health": "health|pharmacy|doctor|صحه|صيدليه|دكتور|gesundheit|apotheke|arzt",
        "Entertainment": "entertainment|cinema|movies|ترفيه|سينما|unterhaltung|kino",
        "Subscriptions": "subscriptions|subscription|اشتراكات|اشتراك|abos|abo|abonnements",
        "Travel": "travel|flights|سفر|طيران|reisen|reise|fluge",
        "Income": "income|salary|wages|earn|earned|received|came in|did i get|دخل|مرتب|قبضت|einkommen|einnahmen|"
            + "gehalt|lohn|verdient|bekommen|erhalten",
        "Transfer": "transfers|transfer|تحويلات|تحويل|uberweisungen|uberweisung"
    ].mapValues { $0.split(separator: "|").map(String.init) }

    static let food = ["food", "اكل", "essen"]

    static let periods: [(SpendingPeriod, String)] = [
        (.thisMonth, "this month|الشهر ده|هذا الشهر|الشهر الحالي|diesen monat|diesem monat|dieser monat"),
        (.lastMonth, "last month|الشهر اللي فات|الشهر الماضي|الشهر السابق|letzten monat|letzter monat|"
            + "im letzten monat"),
        (.thisYear, "this year|السنه دي|هذا العام|هذه السنه|dieses jahr|diesem jahr"),
        (.lastDays(7), "last week|last 7 days|اخر اسبوع|اخر 7 ايام|letzte woche|letzten 7 tage|letzten 7 tagen"),
        (.lastDays(30), "last 30 days|اخر 30 يوم|letzten 30 tage|letzten 30 tagen"),
        (.month(1), "january|يناير|januar"), (.month(2), "february|فبراير|februar"), (.month(3), "march|مارس|marz"),
        (.month(4), "april|ابريل"), (.month(5), "may|مايو|mai"), (.month(6), "june|يونيو|juni"),
        (.month(7), "july|يوليو|juli"), (.month(8), "august|اغسطس"), (.month(9), "september|سبتمبر"),
        (.month(10), "october|اكتوبر|oktober"), (.month(11), "november|نوفمبر"),
        (.month(12), "december|ديسمبر|dezember")
    ]

    static let aggregates: [(SpendingAggregate, String)] = [
        (.total, "total|اجمالي|مجموع|insgesamt|gesamt|summe"),
        (.count, "how many|كام مره|عدد|wie oft|wie viele"),
        (.average, "average|on average|متوسط|في المتوسط|durchschnitt|im durchschnitt|durchschnittlich"),
        (.largest, "largest|biggest|most expensive|اكبر|اغلي|größte|größten|teuerste|teuersten")
    ]

    /// Words that ask about money going out.
    static let spending = """
    spend|spent|spending|cost|costs|pay|paid|expenses|purchases|purchase|payments|payment|
    صرفت|دفعت|كلفتني|كلفني|مصاريف|مصروف|صرف|
    ausgegeben|bezahlt|gezahlt|gekostet|kosten|ausgaben|zahlung|zahlungen
    """

    /// Questions about a balance or a debt, made of words that are harmless one by one.
    static let unsupported = "do i have|have to"

    /// Everyday words that a model may turn into a category. A list, not a guess: any other unknown word,
    /// such as a shop or "yesterday", means the question is not understood.
    static let topics = """
    flat|house|apartment|landlord|cafe|cafes|lunch|dinner|takeaway|train|trains|fuel|petrol|
    getting around|getting around town|medicine|medicines|dentist|film|films|concert|concerts|games|
    streaming|streaming services|membership|memberships|power|water|internet|electric|gas|
    trip|trips|holiday|holidays|hotel|hotels|
    wohnung|mittagessen|abendessen|zug|benzin|tanken|medikamente|zahnarzt|filme|konzert|konzerte|spiele|wasser|urlaub
    """

    static let filler = """
    how much|    i|did|do|have|has|my|me|the|a|an|on|in|at|for|of|to|from|with|what|was|is|are|and|times|
    transactions|transaction|account|money|much|so far|
    كام|في|علي|ع|من|انا|هو|ايه|و|مره|عمليه|حساب|فلوس|بتاع|بتاعي|
    wie viel|wieviel|ich|habe|haben|hat|mein|meine|meinen|meinem|meiner|der|die|das|den|dem|ein|eine|einen|war|
    waren|ist|sind|
    und|für|bei|beim|im|am|von|vom|aus|mit|auf|geld|konto|transaktionen|bisher
    """

    /// A shop's name is read only after one of these.
    static let placeWords = "at|from|in|on|to|with|for|في|من|علي|ع|عند|für|bei|beim|im|am|von|vom|aus|mit|auf"

    /// Exceptions, comparisons and dates the rules refuse. A shop or account called one of these is ignored.
    /// "über" is left out: without its dots it is the shop Uber. It is still a word the rules do not know.
    static let reserved = """
    except|excluding|exclude|without|but|not|no|minus|apart|besides|other|than|or|only|
    over|under|above|below|more|less|between|before|after|since|until|till|around|about|
    yesterday|today|tonight|tomorrow|morning|evening|night|weekend|day|days|week|weeks|month|months|
    quarter|q1|q2|q3|q4|year|years|hour|hours|last|next|past|previous|ago|christmas|ramadan|easter|summer|winter|
    monday|tuesday|wednesday|thursday|friday|saturday|sunday|
    غير|ماعدا|عدا|الا|بدون|بس|او|اكتر|اكثر|اقل|فوق|تحت|بين|قبل|بعد|لحد|حوالي|
    امبارح|النهارده|اليوم|بكره|يوم|ايام|اسبوع|اسابيع|شهر|شهور|سنه|سنين|عام|رمضان|العيد|الصيف|الشتا|
    السبت|الاحد|الاتنين|الاثنين|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه|
    außer|ausser|ohne|aber|nicht|kein|keine|nur|oder|mehr|weniger|als|unter|zwischen|vor|nach|seit|bis|
    gestern|heute|morgen|abend|nacht|wochenende|tag|tage|tagen|woche|wochen|monat|monate|monaten|jahr|jahre|jahren|
    quartal|letzte|letzten|letzter|letztes|nächste|nächsten|vorige|vorigen|ungefähr|etwa|weihnachten|ostern|sommer|
    montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag
    """
}
