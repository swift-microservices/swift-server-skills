import BookshelfAuthentication
import LoansCore

/// Answers the loans it was given as the last page, or throws the error it was given.
struct MockListAllLoansUseCase: ListAllLoansUseCaseProtocol {
    var loans: [Loan] = []
    var error: ListAllLoansUseCaseError?

    func callAsFunction(
        subject: UserIdentity,
        input: ListAllLoansUseCaseInput
    ) async throws(ListAllLoansUseCaseError) -> KeyedPage<Loan> {
        if let error {
            throw error
        }

        return KeyedPage(items: loans, nextPageToken: nil)
    }
}
