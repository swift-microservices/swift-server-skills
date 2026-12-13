package import BookshelfCore

package protocol ListLoansUseCaseProtocol: Sendable {
    /// Answers a page of the signed-in member's own loans, newest first.
    func callAsFunction(
        subject: UserIdentity,
        input: ListLoansUseCaseInput
    ) async throws(ListLoansUseCaseError) -> [Loan]
}
