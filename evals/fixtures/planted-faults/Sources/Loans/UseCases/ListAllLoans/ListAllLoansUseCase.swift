package import BookshelfCore
package import LoansCore
package import Persistence

/// An administrator reads every member's loans, a page at a time.
package struct ListAllLoansUseCase<DatabaseType>: ListAllLoansUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: ListAllLoansUseCaseScope {
    private let database: DatabaseType

    package init(database: DatabaseType) {
        self.database = database
    }

    package func callAsFunction(
        subject: UserIdentity,
        input: ListAllLoansUseCaseInput
    ) async throws(ListAllLoansUseCaseError) -> Page<Loan> {
        do {
            return try await database.withTransaction { scope in
                try await scope.loanRepository.allLoans(page: input.page, pageSize: input.pageSize)
            }
        } catch {
            throw ListAllLoansUseCaseError(code: .internal, cause: error)
        }
    }
}
