package import BookshelfCore
package import LoansCore
package import Persistence

/// The signed-in member reads their own loans, a page at a time. Runs as `bookshelf_app`.
package struct ListLoansUseCase<DatabaseType>: ListLoansUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: ListLoansUseCaseScope {
    private let database: DatabaseType

    package init(database: DatabaseType) {
        self.database = database
    }

    package func callAsFunction(
        subject: UserIdentity,
        input: ListLoansUseCaseInput
    ) async throws(ListLoansUseCaseError) -> [Loan] {
        do {
            return try await database.withTransaction { scope in
                try await scope.loanRepository.loans(page: input.page, pageSize: input.pageSize)
            }
        } catch {
            throw ListLoansUseCaseError(code: .internal, cause: error)
        }
    }
}
