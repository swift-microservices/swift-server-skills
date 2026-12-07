# Postgres

The Postgres adapter, database roles and row-level security, and migrations.

## Contents
- The Postgres target
- Database roles
- Row-level security
- Binding the tenant
- Organization tenants
- Repositories and statements
- Paged statements
- Migrations

## The Postgres target

XPostgres implements Core's repositories over swift-persistence-postgres and PostgresNIO. Folders are as the **architecture** skill's folders give them. Scopes and migrations are `package`; repositories and statements are internal, since only scopes build them.

## Database roles

Each service's database has an owner and a role per purpose (the **architecture** skill's data placement). A process connects as one or more roles, each through its own `PostgresClient` and `PostgresDatabase`:

| Role | Connects | Sees | Scope |
|---|---|---|---|
| Owner | `migrate` and `build-indexes`, for migrations and indexes only ([Postgres logins](transport.md#postgres-logins)) | Everything; bypasses row-level security | none |
| `<x>_service` | `serve`, for anyone's and the caller's own RPCs | Tenant tables narrowed to the bound caller; untenanted tables whole | `Postgres<X>Scope` |
| `<x>_internal` | `serve`, for administrators' and internal RPCs, anyone's that reach tenant rows with no caller bound, and a caller's that must reach rows outside the caller's tenant, such as adding someone who isn't a member yet; an operator's short-lived commands | Every row, through its own policy | `Postgres<X>InternalScope` |
| `<x>_worker` | `worker run`, for system use cases (the **architecture** skill's) | Every row, through its own policy | `Postgres<X>WorkerScope` |

`internal` in a role's name says no single tenant is bound, so the use case confines the work: it names what the role sees, where the `Internal` of `XInternalService` names who calls.

A service declares only the roles it uses: Catalog has no tenant table and runs everything as `catalog_service`, its worker included, so that role's scope also adopts its system use cases' scope protocols. A use case runs on its role's `PostgresDatabase`: the tenant database (`<x>_service`), the internal database or the worker's database.

Row-level security holds while the role a transaction runs as is neither a superuser nor the table's owner and lacks `BYPASSRLS`, and the caller is bound per transaction ([binding the tenant](#binding-the-tenant)). [Postgres logins](transport.md#postgres-logins) says who creates the roles.

The internal and worker roles see every row, so a query on them that acts for one user, a system use case's included, names that user in its `WHERE`, and a write names the tenant in its `WHERE` or its values.

```swift
package import LoansCore
package import Logging
package import PersistencePostgres
package import PostgresNIO

/// A unit of work as `loans_service`, whose policy narrows `loans` to the bound caller's rows.
package struct PostgresLoansScope:
    PostgresScope, BorrowBookUseCaseScope, ReturnBookUseCaseScope, ListLoansUseCaseScope
{
    package let loanRepository: any LoanRepository

    package init(connection: PostgresConnection, logger: Logger) {
        self.loanRepository = PostgresLoanRepository(connection: connection)
    }
}
```

- A scope adopts exactly the scope protocols of the use cases that may run as its role. `PostgresLoansInternalScope` adopts `ListAllLoansUseCaseScope`; `PostgresLoansWorkerScope` adopts `MarkLoanOverdueUseCaseScope`. So the compiler checks which role each use case runs as.
- Several scopes hold the same repository types; each is built over its own role's connection alone.

## Row-level security

A tenant table's policy decides which rows each statement sees and writes, from the caller bound to the transaction:

```sql
ALTER TABLE loans ENABLE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation ON loans
    USING (user_id = (SELECT NULLIF(current_setting('app.caller_user_id', true), '')::uuid));

CREATE POLICY internal_all ON loans TO "loans_internal" USING (true);
CREATE POLICY worker_all ON loans TO "loans_worker" USING (true);
```

- `CreateLoansRLSPolicy(internalRole:workerRole:)` takes the role names as `GrantServiceRolePrivileges(role:)` does ([migrations](#migrations)).
- The tenant policy is a predicate on the tenant alone; the use case checks the caller's role, such as administrator.
- `NULLIF(…, '')` is required: a pooled connection that has carried the setting reads `''` in a later transaction, and `''::uuid` is an error.
- With no caller bound, the tenant policy matches no row.
- Untenanted tables carry no policy: public data (`books`) and rows found by a secret on anonymous paths, where no caller is bound yet (refresh tokens by digest).

## Binding the tenant

The swift-microservices libraries and `<project>-core` carry the caller from the token to the transaction:

1. `BearerAuthenticationInterceptor` binds the token's `Principal<UserIdentity, String>` in `OperationContext`.
2. `UserSettingsInterceptor` from `<Project>Persistence`, which a service with tenant tables applies after it to the same descriptors, binds `OperationContext.postgresSettings = .user(identity)`, which is `["app.caller_user_id": "<lowercased user id>"]`, when a user is bound.
3. `PostgresDatabase.withTransaction` applies the settings transaction-local as each transaction begins, before it builds the scope, so each ends with its transaction.

```swift
public struct UserSettingsInterceptor: ServerInterceptor {
    public init() {}

    public func intercept<Input: Sendable, Output: Sendable>(
        request: StreamingServerRequest<Input>,
        context: ServerContext,
        next:
            @concurrent @Sendable (
                _ request: StreamingServerRequest<Input>,
                _ context: ServerContext
            ) async throws -> StreamingServerResponse<Output>
    ) async throws -> StreamingServerResponse<Output> {
        …
    }
}
```

In a modular monolith with direct calls (the **architecture** skill's how modules talk), `<Project>Persistence`'s `UserSettingsMiddleware` binds the same settings as a Hummingbird middleware after `BearerAuthenticationMiddleware`, which binds the same principal.

## Organization tenants

When rows belong to an organization the caller acts for, the organization is a second tenant beside the user. Bookshelf's librarians act for a branch, reading the loans it made:

```sql
CREATE POLICY organization_isolation ON loans FOR SELECT
    USING (branch_id = (SELECT NULLIF(current_setting('app.caller_organization_id', true), '')::uuid));
```

- The token's optional `org`, `organizationID` on `UserIdentity`, names the organization its session acts for (the **authentication** skill's payload).
- `PostgresSettings.user(_:)` binds `app.caller_organization_id` beside `app.caller_user_id` when the identity names an organization.
- The table's policy is `organization_isolation`, the tenant policy's predicate over the column that names the organization (`branch_id`). A table that users and organizations both own rows of, as `loans` is a member's and a branch's, carries both policies.
- A policy may reach its tenant through the table that links them, with the state that makes the link one, and stays a predicate on the tenant alone: `USING (EXISTS (SELECT 1 FROM memberships WHERE … AND status = 'active'))`.
- `USING` also checks what a statement writes, so a tenant writes only its own rows; a policy that lets a tenant only read is `FOR SELECT`. A table every caller reads and one organization writes carries `everyone_read FOR SELECT USING (true)` beside its tenant policy.
- Policies combine with `OR`: a role's `USING (true)` widens only that role, and a session acting for an organization reaches the organization's rows through the caller's own use cases too. So a caller's own list names the user in its `WHERE` (`LoansByUserIDStatement`), and so does each of the caller's own writes where the organization's policy lets it write.
- The use case reads the organization from `subject` (the **architecture** skill's authorization).

## Repositories and statements

```swift
struct PostgresLoanRepository: LoanRepository {
    let connection: PostgresConnection

    func activeLoans(userID: UUID) async throws -> [Loan] {
        let statement = ActiveLoansByUserIDStatement(userID: userID)
        let rows = try await connection.execute(statement, logger: Logger.current)
        return try await Array(rows)
    }

    …
}

/// Creates a loan, or returns the one an earlier request with the same key created for the same book.
struct CreateLoanStatement: PostgresPreparedStatement {
    static let sql = """
        INSERT INTO loans (idempotency_key, user_id, book_id, due_date)
        VALUES ($1, $2, $3, $4)
        ON CONFLICT ON CONSTRAINT loans_idempotency_key_key DO UPDATE
            SET idempotency_key = EXCLUDED.idempotency_key
            WHERE loans.book_id = EXCLUDED.book_id
        RETURNING id, user_id, book_id, status, due_date, creation_date
        """

    let command: CreateLoanCommand

    func makeBindings() throws -> PostgresBindings {
        var bindings = PostgresBindings()
        bindings.append(command.idempotencyKey)
        bindings.append(command.userID)
        bindings.append(command.bookID)
        bindings.append(command.dueDate)
        return bindings
    }

    func decodeRow(_ row: PostgresRow) throws -> Loan {
        try Loan(row: row)
    }
}
```

- Every query is a prepared statement with bindings.
- A statement lists its columns, in the order `Model+PostgresRow.swift` decodes them as one tuple (`row.decode((UUID, UUID, …).self)`).
- A Core enum or validated value is `RawRepresentable`, and XPostgres conforms it to `PostgresDecodable` in an empty extension, `extension LoanStatus: PostgresDecodable {}` in `Extensions/LoanStatus+PostgresDecodable.swift`. PostgresNIO decodes it by its raw value, so the row's tuple names `LoanStatus` itself, and a stored value the type refuses throws PostgresNIO's decoding error, which propagates like a driver's (the **architecture** skill's errors). A statement binds the raw value, `command.status.rawValue`.
- An idempotent create is one statement, as `CreateLoanStatement` shows. Its key is unique with its owner, as the constraint `<table>_idempotency_key_key` (`UNIQUE (user_id, idempotency_key)`), and its conflict clause is a no-op `DO UPDATE SET` whose `WHERE` matches the stored values to the request's, so `RETURNING` gives a retry the row its first request created. A key reused for another request returns no row, which the repository throws as `LoanRepositoryError.idempotencyConflict`.
- Only a rule over a count no constraint can state, such as the loan limit, takes an advisory lock: a transaction-scoped one on what it counts, as `lockLoans(userID:)` runs `SELECT pg_advisory_xact_lock(hashtextextended('loans:' || $1::text, 0))`. The key starts with what it guards, so locks on different things for one id stay apart.
- Any other unique violation the use case acts on is mapped by constraint name: `catch let error as PSQLError where error.serverInfo?[.sqlState] == "23505"`, then a `switch` on `error.serverInfo?[.constraintName]` that throws the repository's case or rethrows.
- A value unique only while its row is active, such as a member's one active loan of a book, is a partial unique index over the active states, `loans_active_user_id_book_id_key` in `CreateLoansTable` ([migrations](#migrations)). Its violation is mapped by name like any other, here to `LoanRepositoryError.alreadyBorrowed`.
- A state transition is one statement whose `WHERE` names the states the row may leave, so a repeat finds no row: `UPDATE loans SET status = 'returned' WHERE id = $1 AND status <> 'returned' RETURNING …`. With no row back, such as for a loan another transaction returned first, the repository returns `nil` (`markReturned(id:) -> Loan?`). The method or command names only the destination.
- A transition that a stored value guards names that value too: `markOverdue(id:)` runs `UPDATE loans SET status = 'overdue' WHERE id = $1 AND status = 'active' AND due_date <= now() RETURNING …`, so a loan extended after its run woke stays active.
- A transition that also writes other columns, or that returns the row to a state it may leave again, keeps each of those writes repeat-safe on its own: it assigns each value outright (`SET due_date = $2`).
- A write that returns its row takes the first of `RETURNING`'s rows.
- A delete is conditional like any transition: its `WHERE` names the row and, on a role that sees every row, its tenant, and it returns the deleted row or `nil`.
- Ids default in the database (`uuidv7()` on Postgres 18 and later), as do creation and update dates; commands carry neither.

## Paged statements

A list pages the way the plan answers: by page number, the default, or by key (the **grpc** skill's lists and pages). A page by page number is two statements on the transaction's connection, the page and the count:

```swift
struct LoansByUserIDStatement: PostgresPreparedStatement {
    static let sql = """
        SELECT id, user_id, book_id, status, due_date, creation_date
        FROM loans
        WHERE user_id = $1
        ORDER BY id DESC
        LIMIT $2 OFFSET ($3 - 1) * $2
        """

    …
}
```

- `CountLoansByUserIDStatement` is `SELECT count(*) FROM loans WHERE user_id = $1`, decoding an `Int`. The repository runs both and returns `Page(items:page:pageSize:totalCount:)`.
- A page by key reads one row more than the page size, so the repository knows whether another page follows: `WHERE id < COALESCE($1, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid) ORDER BY id DESC LIMIT $2 + 1`, the greatest UUID standing for no token. It returns `KeyedPage(items:nextPageToken:)` without the extra row and, when that row came back, the last kept item's id as the token.
- Both order by `id DESC`, and the statement turns a page number into an offset.
- Each column a policy or a list's `WHERE` filters on leads an index, with `id` after it when the list orders by it, so a page and its policy read only the rows they need: `loans` has `(user_id, id DESC)` for `tenant_isolation` and `ListLoans`, and `(branch_id, id DESC)` for `organization_isolation`. Its table's migration or `build-indexes` creates it ([migrations](#migrations)).
- A list with an order of its own, such as a book's loans by due date, orders by its columns, then `id`, so the order is total. An order the client chooses is a Core enum the statement maps to a fixed `ORDER BY` with a `CASE` over the bound raw value.
- A read with more than three filters takes them as one value, `<Resource>Query` (the **architecture** skill's folders). A search's predicate uses the operator its index serves, and its threshold is the policy's.

## Migrations

```swift
package struct CreateLoansTable: DatabaseMigration {
    package init() {}

    package func apply(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query(
            """
            CREATE TABLE loans (
                id UUID PRIMARY KEY DEFAULT uuidv7(),
                idempotency_key TEXT NOT NULL,
                user_id UUID NOT NULL,
                book_id UUID NOT NULL,
                status TEXT NOT NULL DEFAULT 'active',
                due_date TIMESTAMPTZ NOT NULL,
                creation_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
                CONSTRAINT loans_idempotency_key_key UNIQUE (user_id, idempotency_key)
            )
            """,
            logger: Logger.current
        )
        try await connection.query(
            """
            CREATE UNIQUE INDEX loans_active_user_id_book_id_key ON loans (user_id, book_id)
            WHERE status <> 'returned'
            """,
            logger: Logger.current
        )
    }

    package func revert(connection: PostgresConnection, logger: Logger) async throws {
        try await connection.query("DROP TABLE IF EXISTS loans", logger: Logger.current)
    }
}
```

- One migration per change, each its own type named for what it does, since postgres-migrations records a migration by its type's name: `GrantServiceRolePrivileges`, `GrantInternalRolePrivileges`, `GrantWorkerRolePrivileges`, `CreateLoansTable`, `CreateLoansRLSPolicy`, `AddLoansReturnDate`.
- A migration keeps the schema usable by the image before it, since a rollback runs that image on the current schema (the **delivery** skill's deployment contract): it expands now and contracts in a later deploy, and a change that renames or moves data ships with code that reads both shapes.
- The deployment creates the roles ([Postgres logins](transport.md#postgres-logins)); migrations grant each what it may do. Role names are cluster-wide, so they carry the service's name (`loans_service`). `GrantServiceRolePrivileges(role:)` grants schema usage, `SELECT, INSERT, UPDATE, DELETE` on tables, the four commands row-level security governs, and `USAGE` on sequences, and the same for future tables through default privileges. In a modular monolith the deployment grants them ([a module's data](transport.md#a-modules-data)). Role names come from configuration and are quoted as identifiers into `PostgresQuery(unsafeSQL:)`, since a statement that names a role takes no bindings.
- XPostgres states the order once, in `Migrations/LoansMigrations.swift`, so the executable and `XPostgresTests` apply the same list:

```swift
/// Every migration of Loans' database, in applied order. Append only.
package enum LoansMigrations {
    package static func all(serviceRole: String, internalRole: String, workerRole: String) -> [any DatabaseMigration] {
        let grantServiceRolePrivileges = GrantServiceRolePrivileges(role: serviceRole)
        …
        let createLoansTable = CreateLoansTable()
        let createLoansRLSPolicy = CreateLoansRLSPolicy(internalRole: internalRole, workerRole: workerRole)
        return [grantServiceRolePrivileges, …, createLoansTable, createLoansRLSPolicy]
    }
}
```

- The executable's `Database/Migrations.swift` reads the names from configuration, adds the list with `add(contentsOf:)` and applies it with `options: .ignoreUnknownMigrations`, so a rolled-back image starts on a schema holding migrations its list lacks. The list is append-only, and an applied migration keeps its type's name and its body.
- `migrate` applies them over a short-lived client, `PostgresClient.withClient(configuration:logger:operation:)` (the **executable** skill's commands).
- An index on a table that already holds many rows is built with `CREATE INDEX CONCURRENTLY`, outside the one transaction pending migrations apply in: XPostgres lists those in `Migrations/LoansIndexes.swift`, and `loans build-indexes` runs each as `CREATE INDEX CONCURRENTLY IF NOT EXISTS`, first dropping one that an interrupted build left invalid (the **executable** skill's commands).
- A backfill of existing rows is a short-lived command on the internal role (the **executable** skill's commands) that updates in batches by id, each batch its own transaction, between the deploy that adds the column and the one that relies on it.
- One process migrates, before serve and the worker start, since postgres-migrations takes no lock (the **delivery** skill's deployment contract).
