package import BookshelfCore
package import Persistence
package import UsersCore

/// The signed-in member reads their account. Runs as `bookshelf_app` with the member bound.
package struct GetAccountUseCase<DatabaseType>: GetAccountUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: GetAccountUseCaseScope {
    private let database: DatabaseType

    package init(database: DatabaseType) {
        self.database = database
    }

    package func callAsFunction(subject: UserIdentity) async throws(GetAccountUseCaseError) -> User {
        do {
            let user = try await database.withTransaction { scope in
                try await scope.userRepository.user(id: subject.userId)
            }
            guard let user else {
                throw GetAccountUseCaseError(code: .notFound)
            }
            return user
        } catch let error as GetAccountUseCaseError {
            throw error
        } catch {
            throw GetAccountUseCaseError(code: .internal, cause: error)
        }
    }
}
