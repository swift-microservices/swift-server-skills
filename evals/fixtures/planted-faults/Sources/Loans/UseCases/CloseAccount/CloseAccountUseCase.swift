package import BookshelfCore
package import LoansCore
import Logging
package import Persistence
package import Users

/// The signed-in member closes their account.
package struct CloseAccountUseCase<DatabaseType>: CloseAccountUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: CloseAccountUseCaseScope {
    private let database: DatabaseType
    private let usersDatabase: any UsersDatabase
    private let emailSender: any LoanEmailSender

    package init(database: DatabaseType, usersDatabase: any UsersDatabase, emailSender: any LoanEmailSender) {
        self.database = database
        self.usersDatabase = usersDatabase
        self.emailSender = emailSender
    }

    package func callAsFunction(subject: UserIdentity) async throws(CloseAccountUseCaseError) {
        do {
            try await database.withTransaction { scope in
                try await scope.loanRepository.deleteAll(userId: subject.userId)
                try await emailSender.sendAccountClosedNotice(to: subject.userId)
            }
            try await usersDatabase.withTransaction { scope in
                try await scope.userRepository.delete(id: subject.userId)
            }
            Logger.current.info("Account closed")
        } catch {
            throw CloseAccountUseCaseError(code: .internal, cause: error)
        }
    }
}
