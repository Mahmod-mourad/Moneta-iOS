/// Checks a draft against the rules, with no network.
struct ValidateTransferUseCase: Sendable {
    func execute(_ draft: TransferDraft) -> ValidationResult {
        TransferRules.validate(draft)
    }
}
