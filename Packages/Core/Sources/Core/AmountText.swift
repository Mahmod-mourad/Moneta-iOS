/// An amount as a person types it.
public enum AmountText {
    /// Arabic-Indic digits and the comma or Arabic decimal separator become plain ASCII, so a
    /// person typing in Arabic gets the same result. Spaces and invisible marks are dropped. Feed the result to
    /// ``Money/init(decimalString:currency:)``, which refuses everything that is not an amount.
    public static func normalized(_ text: String) -> String {
        let plain = TypedText.withASCIIDigits(TypedText.withoutInvisibleMarks(text))
        return String(plain.filter { !$0.isWhitespace }.map { $0 == "," || $0 == "٫" ? "." : $0 })
    }
}
