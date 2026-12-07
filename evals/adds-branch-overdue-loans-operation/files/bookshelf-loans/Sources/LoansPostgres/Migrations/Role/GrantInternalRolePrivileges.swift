package import Logging
package import PostgresMigrations
package import PostgresNIO

/// Grants `loans_internal`, the role `serve` connects as for administrators' RPCs, what it may do on Loans' tables.
///
/// It sees every loan through its own policy, since no single tenant is bound, so its use cases confine the work.
/// Like the service role, the deployment creates it owning nothing and without `BYPASSRLS`, and it never gets
/// `TRUNCATE`.
package struct GrantInternalRolePrivileges: DatabaseMigration {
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
