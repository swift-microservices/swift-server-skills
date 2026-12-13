package import BookshelfCore
package import LoansCore
import Logging
package import Persistence

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// The signed-in member returns a book they borrowed.
///
/// Another member's loan reads as a missing one. Runs as `bookshelf_app` with the member bound, so
/// row-level security narrows `loans` to their rows.
package struct ReturnBookUseCase<DatabaseType>: ReturnBookUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: ReturnBookUseCaseScope {
    private let database: DatabaseType

    package init(database: DatabaseType) {
        self.database = database
    }

    package func callAsFunction(
        subject: UserIdentity,
        input: ReturnBookUseCaseInput
    ) async throws(ReturnBookUseCaseError) -> Loan {
        do {
            let loan = try await database.withTransaction { scope in
                guard let loan = try await scope.loanRepository.loan(id: input.loanId), loan.userId == subject.userId else {
                    throw ReturnBookUseCaseError(code: .loanNotFound)
                }
                guard let returnedLoan = try await scope.loanRepository.markReturned(id: loan.id) else {
                    throw ReturnBookUseCaseError(code: .alreadyReturned)
                }
                return returnedLoan
            }
            Logger.current.info("Book returned", metadata: ["loanId": "\(loan.id.uuidString.lowercased())"])
            return loan
        } catch let error as ReturnBookUseCaseError {
            throw error
        } catch {
            throw ReturnBookUseCaseError(code: .internal, cause: error)
        }
    }
}
