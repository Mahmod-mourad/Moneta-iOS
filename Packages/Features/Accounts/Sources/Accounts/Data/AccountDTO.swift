import Core
import MonetaNetworking

struct AccountDTO: Decodable, Sendable {
    let id: String
    let name: String
    let type: String
    let currency: String
    let balance: String
}

struct AccountListDTO: Decodable, Sendable {
    let items: [AccountDTO]
}

enum AccountsEndpoints {
    static func list() -> Endpoint<AccountListDTO> { .get("/accounts") }
}

enum AccountMapper {
    /// Nil for a currency the app does not support or a balance it cannot read exactly.
    static func account(from dto: AccountDTO) -> Account? {
        guard let currency = Currency(rawValue: dto.currency),
              let balance = Money(decimalString: dto.balance, currency: currency)
        else { return nil }
        return Account(id: dto.id, name: dto.name, kind: AccountKind(rawValue: dto.type) ?? .other, balance: balance)
    }
}
