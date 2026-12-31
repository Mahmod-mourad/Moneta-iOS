import Core
import Foundation

/// Exact or not at all: one amount or one day that cannot be read refuses the whole card.
enum BankFiguresMapper {
    struct Unreadable: Error {}

    static func balances(_ dto: BalancesDTO) throws -> BankFigures {
        try .balances(
            accounts: dto.accounts.map {
                try BankAccountBalance(name: $0.name, balance: money($0.amount, $0.currency))
            },
            totals: dto.totals.map(money)
        )
    }

    static func spending(_ dto: SpendingDTO) throws -> BankFigures {
        try .spending(BankSpending(
            days: days(DaysDTO(from: dto.from, to: dto.to)),
            category: category(dto.category),
            totals: dto.totals.map(money),
            byCategory: dto.byCategory.map {
                try BankCategorySpending(
                    category: $0.category, payments: count($0.payments), amount: money($0.amount, $0.currency)
                )
            }
        ))
    }

    static func comparison(_ dto: ComparisonDTO) throws -> BankFigures {
        try .comparison(BankComparison(
            first: days(dto.first),
            second: days(dto.second),
            category: category(dto.category),
            spent: dto.comparison.map {
                try BankPair(first: money($0.first, $0.currency), second: money($0.second, $0.currency))
            }
        ))
    }

    static func budgets(_ dto: BudgetsDTO) throws -> BankFigures {
        try .budgets(dto.budgets.map {
            try BankBudget(
                category: $0.category, limit: money($0.limit, $0.currency), spent: money($0.spent, $0.currency)
            )
        })
    }

    static func payments(_ dto: PaymentsDTO) throws -> BankFigures {
        try .payments(BankPayments(
            shown: dto.payments.map {
                try BankPayment(
                    day: day($0.day), merchant: $0.merchant, category: $0.category,
                    amount: money($0.amount, $0.currency)
                )
            },
            found: count(dto.found),
            spent: dto.spent?.map(money)
        ))
    }

    static func help(_ dto: HelpDTO) -> BankFigures {
        .help(dto.pages.map { BankHelpPage(title: $0.title, text: $0.text) })
    }

    private static func money(_ dto: AmountDTO) throws -> Money { try money(dto.amount, dto.currency) }

    private static func money(_ amount: String, _ code: String) throws -> Money {
        guard let currency = Currency(rawValue: code), let money = Money(decimalString: amount, currency: currency)
        else { throw Unreadable() }
        return money
    }

    private static func days(_ dto: DaysDTO) throws -> BankDays {
        try BankDays(first: day(dto.from), last: day(dto.to))
    }

    private static func day(_ text: String) throws -> Date {
        guard text.count == 10 else { throw Unreadable() }
        return try Date.ISO8601FormatStyle().year().month().day().parse(text)
    }

    private static func category(_ name: String) -> String? { name == "all" ? nil : name }

    private static func count(_ number: Int) throws -> Int {
        guard number >= 0 else { throw Unreadable() }
        return number
    }
}
