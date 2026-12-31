import Core
import Foundation

/// The tools of the bank, by the names that it has for them.
enum BankTool: String {
    case balances = "get_balances"
    case spending = "get_spending"
    case comparison = "compare_spending"
    case budgets = "get_budgets"
    case payments = "find_payments"
    case help = "search_help"

    var lookUp: BankLookUp {
        switch self {
        case .balances: .balances
        case .spending: .spending
        case .comparison: .comparison
        case .budgets: .budgets
        case .payments: .payments
        case .help: .help
        }
    }
}

/// One result of a tool. Its shape depends on the tool.
struct BankCardDTO: Decodable {
    /// Nil for a tool of a newer bank, and for a card with anything in it that cannot be read exactly.
    let figures: BankFigures?

    enum CodingKeys: CodingKey { case tool, result }

    init(from decoder: any Decoder) throws {
        let card = try decoder.container(keyedBy: CodingKeys.self)
        let tool = try BankTool(rawValue: card.decode(String.self, forKey: .tool))
        figures = tool.flatMap { try? Self.figures(of: $0, in: card) }
    }

    private static func figures(
        of tool: BankTool, in card: KeyedDecodingContainer<CodingKeys>
    ) throws -> BankFigures {
        func result<Result: Decodable>(_ type: Result.Type) throws -> Result {
            try card.decode(type, forKey: .result)
        }
        switch tool {
        case .balances: return try BankFiguresMapper.balances(result(BalancesDTO.self))
        case .spending: return try BankFiguresMapper.spending(result(SpendingDTO.self))
        case .comparison: return try BankFiguresMapper.comparison(result(ComparisonDTO.self))
        case .budgets: return try BankFiguresMapper.budgets(result(BudgetsDTO.self))
        case .payments: return try BankFiguresMapper.payments(result(PaymentsDTO.self))
        case .help: return try BankFiguresMapper.help(result(HelpDTO.self))
        }
    }
}
