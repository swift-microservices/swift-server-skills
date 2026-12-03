import BookshelfAuthentication
import LoansCore

/// Answers an empty page, or throws the error it was given.
struct MockListLoansUseCase: ListLoansUseCaseProtocol {
    var error: ListLoansUseCaseError?

    func callAsFunction(
        subject: UserIdentity,
        input: ListLoansUseCaseInput
    ) async throws(ListLoansUseCaseError) -> Page<Loan> {
        if let error {
            throw error
        }

        return Page(items: [], page: input.page, pageSize: input.pageSize, totalCount: 0)
    }
}
