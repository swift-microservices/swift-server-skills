# Postgres

Row-level security, statements, repositories, migrations and indexes, on Postgres 18. Every statement names its tables with their schema.

## Contents
- Row-level security
- Organizations
- Statements
- Repositories
- Migrations
- Indexes

## Row-level security

A table of users' rows opens them to the user bound to the transaction, and to the worker:

```sql
ALTER TABLE loans.loans ENABLE ROW LEVEL SECURITY;

CREATE POLICY user_isolation ON loans.loans TO bookshelf_app
    USING (user_id = (SELECT NULLIF(current_setting('app.current_user_id', true), '')::uuid));

CREATE POLICY administrator_read ON loans.loans FOR SELECT TO bookshelf_app
    USING ((SELECT current_setting('app.current_user_role', true)) = 'admin');

CREATE POLICY service_all ON loans.loans TO bookshelf_service USING (true) WITH CHECK (true);
```

- `<Project>Postgres`'s `PostgresSettings.userIdentity(_:)` gives the two settings, the id written lowercase, and `UserIdentityPostgresDatabase` binds them around each transaction:

  ```swift
  package func withTransaction<T: Sendable>(_ operation: (Scope) async throws -> T) async throws -> T {
      guard let identity = UserIdentity.current else {
          return try await database.withTransaction(operation)
      }

      return try await withPostgresSettings(merging: .userIdentity(identity)) {
          try await database.withTransaction(operation)
      }
  }
  ```

  The `PostgresDatabase` it wraps applies the bound settings with `set_config(…, true)`, so they end with the transaction. With no user bound, `user_isolation` matches no row.
- A table users only read gets `user_isolation` as `FOR SELECT`. One administrators read adds `administrator_read`, and one they write, `administrator_all`.
- A row that belongs to a user through another table uses that table: `EXISTS (SELECT 1 FROM … WHERE …)`.
- Identity's own tables add `identity_all`, and `users` adds `identity_read`, `FOR SELECT`; their migrations grant the role the same. A table only signing in touches, such as `refresh_tokens`, has no policy for the app role.
- A table with no user's rows, such as `catalog.books`, has no policy. Its administrators' use cases check the role.

## Organizations

Where people act for an organization, such as a library's branch, the organization is a second owner of rows beside the user:

- The token a request carries names the organization its session acts for, and `UserIdentity` carries it as `organizationId`.
- `userIdentity(_:)` binds `app.current_organization_id` beside the user's, and `organization_isolation` compares the row's column with it.
- A statement names whose rows it wants, the user's or the organization's, since the policies combine with `OR`.

## Statements

```swift
/// Creates a loan, with the id the database assigns, and returns it; a member who has the book on
/// loan fails the unique index.
struct CreateLoanStatement: PostgresPreparedStatement {
    static let sql = """
        INSERT INTO loans.loans (user_id, book_id, due_date)
        VALUES ($1, $2, $3)
        RETURNING id, user_id, book_id, status, due_date, creation_date
        """

    let command: CreateLoanCommand

    func makeBindings() throws -> PostgresBindings {
        var bindings = PostgresBindings()
        bindings.append(command.userId)
        bindings.append(command.bookId)
        bindings.append(command.dueDate)
        return bindings
    }

    func decodeRow(_ row: PostgresRow) throws -> Loan {
        try Loan(row: row)
    }
}
```

- Every query is a prepared statement with bindings, in a file of its own.
- A model's statements return the same columns in the same order, which `Loan+PostgresRow.swift` decodes as one tuple: `row.decode((UUID, UUID, UUID, LoanStatus, Date, Date).self)`.
- An enum or a checked value decodes through an empty conformance, `extension LoanStatus: PostgresDecodable {}`, and a statement binds its `rawValue`. One that is also `Codable`, such as `EmailAddress`, writes the conformance's initializer out, reading a `String` and making the value.
- A change of state names the states the row may leave, so a repeat finds no row:

  ```sql
  UPDATE loans.loans SET status = 'overdue'
  WHERE id = $1 AND status = 'active' AND due_date <= now()
  RETURNING …
  ```

- An idempotent write is `INSERT … ON CONFLICT (<key>) DO UPDATE SET … WHERE` the stored row is the same request's. No row back means the key was used for something else.
- A lock on what a rule counts is `SELECT pg_advisory_xact_lock(hashtextextended('loans.loans:' || $1::text, 0))`, whose key starts with what it guards.
- A list is paged by number, newest first, by two statements with one filter:

  ```sql
  SELECT … FROM loans.loans WHERE user_id = $1
  ORDER BY id DESC LIMIT $2 OFFSET ($3 - 1) * $2

  SELECT count(*) FROM loans.loans WHERE user_id = $1
  ```

## Repositories

```swift
struct PostgresLoanRepository: LoanRepository {
    let connection: PostgresConnection

    func create(_ command: CreateLoanCommand) async throws -> Loan {
        do {
            let statement = CreateLoanStatement(command: command)
            let rows = try await connection.execute(statement, logger: Logger.current)
            for try await loan in rows {
                return loan
            }
            throw PostgresRepositoryError.noRowReturned
        } catch let error as PSQLError where error.serverInfo?[.sqlState] == PostgresError.Code.uniqueViolation.raw {
            throw LoanRepositoryError.alreadyBorrowed
        }
    }

    …
}
```

- One row is `for try await row in rows { return row }`, then `nil`, or `PostgresRepositoryError.noRowReturned` where a row always comes back. `Array(rows)` is for lists.
- A paged read runs its list and its count, and returns `Page(items:pagination:)`.
- A violation a use case decides on becomes the repository's own error, told apart by `serverInfo?[.constraintName]` when the table has several. Every other error passes through unchanged.
- The repository and its statements are internal to the target; the scope and the migrations are `package`.

## Migrations

```swift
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
    }

    package func revert(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query("DROP TABLE IF EXISTS loans.loans", logger: logger)
    }
}
```

- `LoansMigrations.all()` returns the module's migrations in applied order, the schema's first, as an array literal. Each module has its own group, `DatabaseMigrationGroup.loans`, so modules migrate apart.
- The list is append-only: an applied migration keeps its type's name, which records it, and its body.
- Types and use cases validate. The database keeps `NOT NULL`, `UNIQUE`, foreign keys inside the schema, and row-level security.
- A migration keeps the schema usable by the image before it, which a rollback runs: expand now, and contract in a later deploy. `migrate` applies with `options: .ignoreUnknownMigrations`, so that image starts beside migrations it doesn't know.

## Indexes

- An index serves a query or a policy that exists: the filtered column, then the sort column. Each is a migration of its own.
- A policy's column is always indexed. Columns that change on a hot path stay unindexed.
- A rule about active rows is a partial unique index: `CREATE UNIQUE INDEX loans_user_id_book_id_active_idx ON loans.loans (user_id, book_id) WHERE status <> 'returned'`.
- On a table that already holds many rows, the operator first runs the same `CREATE INDEX CONCURRENTLY`, which can't run in `migrate`'s transaction, and the migration is `CREATE INDEX IF NOT EXISTS`.
