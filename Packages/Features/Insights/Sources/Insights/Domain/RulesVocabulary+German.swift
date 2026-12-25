extension RulesVocabulary {
    /// German with the loanwords it uses. "in Essen" is the city and "Essen" alone is food, so the first is refused.
    static let german = RulesVocabulary(
        categories: [
            "Dining": "restaurants|restaurant|essen gehen|kaffee",
            "Groceries": "lebensmittel|supermarkt",
            "Transport": "transport|taxi|bus|verkehr|fahrkarten",
            "Shopping": "shopping|kleidung",
            "Rent": "miete",
            "Utilities": "nebenkosten|rechnungen|strom",
            "Health": "gesundheit|apotheke|arzt",
            "Entertainment": "entertainment|unterhaltung|kino",
            "Subscriptions": "abos|abo|abonnements",
            "Travel": "reisen|reise|flüge",
            "Income": "einkommen|einnahmen|gehalt|lohn|verdient|bekommen|erhalten",
            "Transfer": "transfers|transfer|überweisungen|überweisung"
        ],
        food: "essen",
        periods: [
            (.thisMonth, "diesen monat|diesem monat|dieser monat"),
            (.lastMonth, "letzten monat|letzter monat|im letzten monat"),
            (.thisYear, "dieses jahr|diesem jahr"),
            (.lastDays(7), "letzte woche|letzten 7 tage|letzten 7 tagen"),
            (.lastDays(30), "letzten 30 tage|letzten 30 tagen"),
            (.month(1), "januar"), (.month(2), "februar"), (.month(3), "märz"), (.month(4), "april"),
            (.month(5), "mai"), (.month(6), "juni"), (.month(7), "juli"), (.month(8), "august"),
            (.month(9), "september"), (.month(10), "oktober"), (.month(11), "november"), (.month(12), "dezember")
        ],
        aggregates: [
            (.total, "total|insgesamt|gesamt|summe"),
            (.count, "wie oft|wie viele"),
            (.average, "durchschnitt|im durchschnitt|durchschnittlich"),
            (.largest, "größte|größten|teuerste|teuersten")
        ],
        spending: "kosten|ausgaben|zahlung|zahlungen",
        paid: "ausgegeben|bezahlt|gezahlt|gekostet",
        having: "habe|hab|haben|hat|geld|konto",
        unsupported: """
        in essen|in der essen|bei essen|aus essen|von essen|
        ist für ausgaben|ist für kosten|ist für zahlungen|ist für zahlung|ist für die zahlung|
        ist für die ausgaben|ist für meine ausgaben|ist für die kosten|ist für die zahlungen
        """,
        topics: """
        wohnung|mittagessen|abendessen|zug|benzin|tanken|medikamente|zahnarzt|film|filme|konzert|konzerte|spiele|
        wasser|urlaub|cafe|cafes|hotel|hotels|internet|gas|streaming
        """,
        filler: """
        wie viel|wieviel|wie hoch|was|ich|mein|meine|meinen|meinem|meiner|der|die|das|den|dem|ein|eine|einen|war|waren|
        ist|sind|und|für|in|bei|beim|im|am|von|vom|aus|mit|auf|transaktionen|bisher
        """,
        placeWords: "für|in|bei|beim|im|am|von|vom|aus|mit|auf",
        articles: "der|die|das|dem|den|meinem|meinen|meiner",
        targetWords: "auf|für"
    )
}
