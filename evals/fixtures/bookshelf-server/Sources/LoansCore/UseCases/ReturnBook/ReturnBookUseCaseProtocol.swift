package import BookshelfCore

package protocol ReturnBookUseCaseProtocol: Sendable {
    /// Ends the signed-in member's loan and answers it.
    func callAsFunction(
        subject: UserIdentity,
        input: ReturnBookUseCaseInput
    ) async throws(ReturnBookUseCaseError) -> Loan
}
