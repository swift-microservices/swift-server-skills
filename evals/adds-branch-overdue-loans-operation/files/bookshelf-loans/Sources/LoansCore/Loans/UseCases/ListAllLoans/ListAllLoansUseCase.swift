package import BookshelfAuthentication
import Logging
package import Persistence

/// Lists every member's loans for an administrator, a page at a time by key, newest first.
///
/// The gateway's administrator context refuses other callers earlier; the role check here is
/// the rule. Runs on the internal database, whose role sees every member's loans.
package struct ListAllLoansUseCase<DatabaseType>: ListAllLoansUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: ListAllLoansUseCaseScope {
    private let database: DatabaseType

    package init(database: DatabaseType) {
        self.database = database
    }

    package func callAsFunction(
        subject: UserIdentity,
        input: ListAllLoansUseCaseInput
    ) async throws(ListAllLoansUseCaseError) -> KeyedPage<Loan> {
        guard subject.role == .admin else {
            Logger.current.warning("Loan list refused: not an administrator")
            throw .forbidden
        }

        do {
            return try await database.withTransaction { scope in
                try await scope.loanRepository.loans(pageToken: input.pageToken, pageSize: input.pageSize)
            }
        } catch is CancellationError {
            throw .unknown
        } catch {
            Logger.current.error("Loan list failed: unknown error", metadata: ["error": "\(error)"])
            throw .unknown
        }
    }
}
