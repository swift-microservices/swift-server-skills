package import Logging
package import PostgresMigrations
package import PostgresNIO

/// Every loan, a row per book borrowed.
package struct CreateLoansTable: DatabaseMigration {
    package var group: DatabaseMigrationGroup { .loans }

    package init() {}

    package func apply(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query(
            """
            CREATE TABLE loans.loans (
                id UUID PRIMARY KEY DEFAULT uuidv7(),
                user_id UUID NOT NULL,
                book_id UUID NOT NULL,
                status TEXT NOT NULL DEFAULT 'active',
                due_date TIMESTAMPTZ NOT NULL,
                creation_date TIMESTAMPTZ NOT NULL DEFAULT now()
            )
            """,
            logger: logger
        )
        try await connection.query(
            """
            CREATE INDEX loans_user_id_idx ON loans.loans (user_id, id DESC)
            """,
            logger: logger
        )
    }

    package func revert(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query("DROP TABLE IF EXISTS loans.loans", logger: logger)
    }
}
