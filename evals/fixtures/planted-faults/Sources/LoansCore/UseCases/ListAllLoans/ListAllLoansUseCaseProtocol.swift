package import BookshelfCore

package protocol ListAllLoansUseCaseProtocol: Sendable {
    /// Answers a page of every member's loans, newest first.
    func callAsFunction(
        subject: UserIdentity,
        input: ListAllLoansUseCaseInput
    ) async throws(ListAllLoansUseCaseError) -> Page<Loan>
}
