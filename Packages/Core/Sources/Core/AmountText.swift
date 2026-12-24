/// An amount as a person types it.
public enum AmountText {
    /// Arabic-Indic digits and the comma or Arabic decimal separator become plain ASCII, so a
    /// person typing in Arabic gets the same result. Spaces are dropped. Feed the result to
    /// ``Money/init(decimalString:currency:)``, which refuses everything that is not an amount.
    public static func normalized(_ text: String) -> String {
        var result = ""
        for character in text where !character.isWhitespace {
            switch character {
            case "٠"..."٩", "۰"..."۹": result.append(asciiDigit(character))
            case ",", "٫": result.append(".")
            default: result.append(character)
            }
        }
        return result
    }

    private static func asciiDigit(_ character: Character) -> Character {
        let value = character.unicodeScalars.first?.value ?? 0
        let base: UInt32 = value >= 0x06F0 ? 0x06F0 : 0x0660
        return Character(String(value - base))
    }
}
