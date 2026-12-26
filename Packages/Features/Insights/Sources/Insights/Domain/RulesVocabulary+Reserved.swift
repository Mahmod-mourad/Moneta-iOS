extension RulesVocabulary {
    /// Exceptions, comparisons and dates the rules refuse. A shop or account called one of these is ignored.
    ///
    /// One list for every language, because a shop's name has no language.
    /// "über" is left out: without its dots it is the shop Uber. It is still a word the rules do not know.
    static let reserved = """
    except|excluding|exclude|without|but|not|no|minus|apart|besides|other|than|or|only|
    over|under|above|below|more|less|between|before|after|since|until|till|around|about|
    yesterday|today|tonight|tomorrow|morning|evening|night|weekend|day|days|week|weeks|month|months|
    may|quarter|q1|q2|q3|q4|year|years|hour|hours|last|next|past|previous|ago|christmas|ramadan|easter|summer|winter|
    monday|tuesday|wednesday|thursday|friday|saturday|sunday|
    غير|ماعدا|عدا|الا|بدون|باستثناء|سوي|بس|او|اكتر|اكثر|اقل|فوق|تحت|بين|قبل|بعد|لحد|حتي|منذ|حوالي|
    امبارح|امس|البارحه|غدا|النهارده|اليوم|بكره|يوم|ايام|اسبوع|اسابيع|شهر|شهور|سنه|سنين|عام|رمضان|العيد|الصيف|الشتا|
    السبت|الاحد|الاتنين|الاثنين|التلات|الثلاثاء|الاربع|الاربعاء|الخميس|الجمعه|
    außer|ausser|ohne|aber|nicht|kein|keine|nur|oder|mehr|weniger|als|unter|zwischen|vor|nach|seit|bis|
    gestern|heute|morgen|abend|nacht|wochenende|tag|tage|tagen|woche|wochen|monat|monate|monaten|jahr|jahre|jahren|
    quartal|letzte|letzten|letzter|letztes|nächste|nächsten|vorige|vorigen|ungefähr|etwa|weihnachten|ostern|sommer|
    montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag
    """
}
