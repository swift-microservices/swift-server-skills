package import Logging
package import PostgresMigrations
package import PostgresNIO

/// Narrows `loans` to the signed-in member's rows for `bookshelf_app`, which an administrator reads whole.
package struct EnableLoansRowLevelSecurity: DatabaseMigration {
    package var group: DatabaseMigrationGroup { .loans }

    package init() {}

    package func apply(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query(
            """
            ALTER TABLE loans.loans ENABLE ROW LEVEL SECURITY
            """,
            logger: logger
        )
        try await connection.query(
            """
            CREATE POLICY user_isolation ON loans.loans TO bookshelf_app
                USING (user_id = current_setting('app.current_user_id', true)::uuid)
            """,
            logger: logger
        )
        try await connection.query(
            """
            CREATE POLICY administrator_read ON loans.loans FOR SELECT TO bookshelf_app
                USING ((SELECT current_setting('app.current_user_role', true)) = 'admin')
            """,
            logger: logger
        )
        try await connection.query(
            """
            CREATE POLICY service_all ON loans.loans TO bookshelf_service USING (true) WITH CHECK (true)
            """,
            logger: logger
        )
    }

    package func revert(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query("ALTER TABLE loans.loans DISABLE ROW LEVEL SECURITY", logger: logger)
    }
}
