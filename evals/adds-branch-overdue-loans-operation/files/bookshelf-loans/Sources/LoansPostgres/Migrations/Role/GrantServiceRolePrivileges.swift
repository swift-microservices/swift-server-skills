package import Logging
package import PostgresMigrations
package import PostgresNIO

/// Grants `loans_service`, the role `serve` connects as for the caller's own RPCs, what it may do on Loans' tables.
///
/// The deployment creates the role owning nothing and without `BYPASSRLS`, so the tenant policies narrow every
/// statement it runs; it never gets `TRUNCATE`, which ignores row-level security.
package struct GrantServiceRolePrivileges: DatabaseMigration {
    private let role: String

    package init(role: String) {
        self.role = role
    }

    package func apply(connection: PostgresConnection, logger: Logger) async throws {
        let escapedRole = role.replacing("\"", with: "\"\"")
        let quotedRole = "\"\(escapedRole)\""
        let statements = [
            "GRANT USAGE ON SCHEMA public TO \(quotedRole)",
            "GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO \(quotedRole)",
            "GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO \(quotedRole)",
            "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO \(quotedRole)",
            "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE ON SEQUENCES TO \(quotedRole)",
        ]

        for sql in statements {
            let query = PostgresQuery(unsafeSQL: sql)
            try await connection.query(query, logger: Logger.current)
        }
    }

    package func revert(connection: PostgresConnection, logger: Logger) async throws {
        let escapedRole = role.replacing("\"", with: "\"\"")
        let quotedRole = "\"\(escapedRole)\""
        let statements = [
            "ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM \(quotedRole)",
            "ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM \(quotedRole)",
            "REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM \(quotedRole)",
            "REVOKE ALL ON ALL TABLES IN SCHEMA public FROM \(quotedRole)",
            "REVOKE USAGE ON SCHEMA public FROM \(quotedRole)",
        ]

        for sql in statements {
            let query = PostgresQuery(unsafeSQL: sql)
            try await connection.query(query, logger: Logger.current)
        }
    }
}
