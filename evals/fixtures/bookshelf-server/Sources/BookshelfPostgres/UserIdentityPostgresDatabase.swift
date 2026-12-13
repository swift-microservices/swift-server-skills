import BookshelfCore
import OperationContext
package import Persistence
package import PersistencePostgres
package import PostgresNIO

/// A `PostgresDatabase` that runs each transaction as the signed-in user, if the request has one.
package struct UserIdentityPostgresDatabase<Scope: PostgresScope>: Database {
    private let database: PersistencePostgres.PostgresDatabase<Scope>

    package init(client: PostgresClient) {
        self.database = PersistencePostgres.PostgresDatabase(client: client)
    }

    package func withTransaction<T: Sendable>(_ operation: (Scope) async throws -> T) async throws -> T {
        var operationContext = OperationContext.current
        if let identity = operationContext.userIdentity {
            operationContext.postgresSettings = .userIdentity(identity)
        }
        return try await OperationContext.withContext(operationContext) {
            try await database.withTransaction(operation)
        }
    }
}
