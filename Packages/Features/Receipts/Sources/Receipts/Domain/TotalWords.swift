/// What the lines of a receipt are called in English, German and Arabic.
enum TotalWords {
    /// What has to be paid. It wins over a "total" before service or tax.
    static let dueWords = [
        "grand total", "amount due", "total due", "balance due", "net total", "total net", "net payable", "to pay",
        "you pay", "payable", "zu zahlen", "gesamtbetrag", "endbetrag", "endsumme", "gesamtsumme", "rechnungsbetrag",
        "zahlbetrag", "المبلغ المستحق", "المبلغ المطلوب", "المطلوب", "الإجمالي النهائي", "صافي الإجمالي"
    ]
    /// What the whole amount is called. "Net" is after a discount in some shops, and before tax in others.
    static let totalWords = [
        "total", "summe", "gesamt", "الإجمالي", "الاجمالي", "إجمالي", "اجمالي", "المجموع", "الصافي"
    ]
    /// Also used for a price before a discount, and for the money that was handed over.
    static let weakWords = ["amount", "betrag", "المبلغ"]
    static let handedOverWords = [
        "paid", "received", "given", "gegeben", "gegebener", "erhalten", "erhaltener", "bezahlt", "المستلم"
    ]
    /// Lines that also have a number and are not the total, even when they contain its word.
    static let otherWords = [
        "subtotal", "sub total", "sub-total", "zwischensumme", "tax", "taxes", "vat", "mwst", "ust", "change",
        "tendered", "discount", "discounts", "saving", "savings", "saved", "rückgeld", "rabatt", "items", "item", "qty",
        "quantity", "pcs", "points", "punkte", "artikel", "menge", "netto", "cash", "bar", "weight",
        "minimum", "kg", "gewicht", "litres", "liters", "liter", "voucher", "coupon", "gutschein", "excl",
        "excluding", "exkl",
        "الفرعي", "ضريبة", "الضريبة", "الباقي", "نقدا", "نقدي", "خصم", "الخصم", "المدفوع", "الكمية", "نقاط",
        "وزن", "الوزن", "كجم", "قسيمة", "غير شامل", "غير شاملة"
    ]
    static let refundWords = [
        "refund", "refunded", "returned", "gutschrift", "erstattung", "rückerstattung", "storno", "مرتجع", "استرداد"
    ]
    static let changeWords = ["change", "rückgeld", "الباقي"]
    static let taxWords = ["tax", "taxes", "vat", "mwst", "ust", "netto", "ضريبة", "الضريبة"]
    /// With tax: then the tax in the line does not make it another amount.
    static let withWords = ["incl", "including", "inkl", "inklusive", "شامل", "شاملة", "شاملا"]
    static let withoutWords = ["excl", "excluding", "exkl", "غير شامل", "غير شاملة"]

    /// Words that may stand in the line of a clear total. Anything else, such as "km", could make it another number.
    /// "You" stays out for "Total 100.00 (you pay 90.00)".
    static let plain = Set((dueWords + totalWords + weakWords + withWords + taxWords + ["القيمة", "المضافة"])
        .flatMap { $0.split(separator: " ").map(String.init) }).subtracting(["you"])
}
