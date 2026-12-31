import Core
import Foundation
import MonetaNetworking
import NetworkingBridge

struct RemoteBankAssistant: BankAssistant {
    let client: APIClient

    func ask(
        _ question: String, timeZone: TimeZone, onLookUp: @escaping @Sendable (BankLookUp) async -> Void
    ) async throws -> BankAnswer {
        // The bank gives a sign of life every ten seconds, so three were missed.
        let endpoint = Endpoint<EmptyResponse>.post(
            "/assistant/questions",
            body: BankQuestionDTO(question: question, timeZone: timeZone.identifier),
            timeout: .seconds(30)
        )
        do {
            for try await event in client.events(endpoint) {
                switch event.name {
                case "step":
                    let tool = try BankTool(rawValue: event.decoded(as: BankStepDTO.self).tool)
                    await onLookUp(tool?.lookUp ?? .other)
                case "answer":
                    return try answer(from: event.decoded(as: BankAnswerDTO.self))
                case "problem":
                    let code = try event.decoded(as: BankProblemDTO.self).code
                    throw code == "assistant_busy" ? BankProblem.busy : .unavailable
                default:
                    continue
                }
            }
        } catch {
            throw problem(from: error)
        }
        // A stopped question ends the events without an error. A connection that closed too early does too.
        try Task.checkCancellation()
        throw BankProblem.unknown
    }

    private func answer(from dto: BankAnswerDTO) -> BankAnswer {
        let figures = dto.cards.compactMap(\.figures)
        return BankAnswer(text: dto.text, figures: figures, hasUnreadable: figures.count < dto.cards.count)
    }

    private func problem(from error: any Error) -> any Error {
        if error is CancellationError || error is BankProblem { return error }
        return switch APIErrorMapping.translate(error) as? AppError {
        case .notFound: BankProblem.notOffered
        case .rateLimited: BankProblem.enoughAsked
        case .serverUnavailable: BankProblem.unavailable
        case .offline: BankProblem.offline
        case .timeout: BankProblem.timeout
        default: BankProblem.unknown
        }
    }
}
