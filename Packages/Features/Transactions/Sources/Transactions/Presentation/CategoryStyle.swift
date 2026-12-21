import SwiftUI

/// The localized name and symbol of a server category. An unknown one keeps the server's word.
struct CategoryStyle {
    let title: Text
    let systemImage: String

    private static let symbols = [
        "Groceries": "cart", "Dining": "fork.knife", "Transport": "bus", "Shopping": "bag",
        "Subscriptions": "repeat", "Health": "cross.case", "Entertainment": "film",
        "Utilities": "bolt", "Travel": "airplane", "Income": "arrow.down.circle", "Rent": "house",
        "Transfer": "arrow.left.arrow.right"
    ]

    static let known = symbols.keys.sorted()

    init(_ category: String) {
        if let symbol = Self.symbols[category] {
            // Built first: an interpolation inside the key would look up "category.%@".
            let key = "category." + category.lowercased()
            title = Text(LocalizedStringKey(key), bundle: .module)
            systemImage = symbol
        } else {
            title = Text(verbatim: category)
            systemImage = "tag"
        }
    }
}
