import Core
import Foundation

struct BankQuestionDTO: Encodable {
    let question: String
    let timeZone: String
}

struct BankStepDTO: Decodable {
    let tool: String
}

struct BankProblemDTO: Decodable {
    let code: String
}

struct BankAnswerDTO: Decodable {
    let text: String?
    let cards: [BankCardDTO]
}

struct AmountDTO: Decodable {
    let amount: String
    let currency: String
}

struct DaysDTO: Decodable {
    let from: String
    let to: String
}

struct BalancesDTO: Decodable {
    struct Account: Decodable {
        let name: String
        let amount: String
        let currency: String
    }

    let accounts: [Account]
    let totals: [AmountDTO]
}

struct SpendingDTO: Decodable {
    struct Category: Decodable {
        let category: String
        let payments: Int
        let amount: String
        let currency: String
    }

    enum CodingKeys: String, CodingKey {
        case from, to, category, totals
        case byCategory = "by_category"
    }

    let from: String
    let to: String
    let category: String
    let totals: [AmountDTO]
    let byCategory: [Category]
}

struct ComparisonDTO: Decodable {
    struct Pair: Decodable {
        let currency: String
        let first: String
        let second: String
    }

    enum CodingKeys: String, CodingKey {
        case category, comparison
        case first = "first_period"
        case second = "second_period"
    }

    let first: DaysDTO
    let second: DaysDTO
    let category: String
    let comparison: [Pair]
}

struct BudgetsDTO: Decodable {
    struct Budget: Decodable {
        let category: String
        let limit: String
        let spent: String
        let currency: String
    }

    let budgets: [Budget]
}

struct PaymentsDTO: Decodable {
    struct Payment: Decodable {
        let day: String
        let merchant: String
        let category: String
        let amount: String
        let currency: String
    }

    let payments: [Payment]
    let found: Int
    let spent: [AmountDTO]?
}

struct HelpDTO: Decodable {
    struct Page: Decodable {
        let title: String
        let text: String
    }

    let pages: [Page]
}
