import LoansPostgres
import Logging
import PostgresMigrations
import PostgresNIO

/// Applies Loans' pending migrations as the database's owner, in the order `LoansMigrations` states.
struct Migrations {
    private let client: PostgresClient
    private let serviceRole: String
    private let internalRole: String

    init(client: PostgresClient, serviceRole: String, internalRole: String) {
        self.client = client
        self.serviceRole = serviceRole
        self.internalRole = internalRole
    }

    func apply() async throws {
        let migrations = DatabaseMigrations()
        let loansMigrations = LoansMigrations.all(serviceRole: serviceRole, internalRole: internalRole)
        await migrations.add(contentsOf: loansMigrations)

        // A rolled-back image starts on a schema that holds migrations its list lacks.
        try await migrations.apply(
            client: client,
            logger: Logger.current,
            dryRun: false,
            options: .ignoreUnknownMigrations
        )
    }
}
