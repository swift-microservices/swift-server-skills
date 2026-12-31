---
name: persistence
description: Keeps Swift server data in Postgres. Use when adding a table, a column or an index, a row-level security policy, a database role, a migration, a Postgres repository or statement, a paged query, or a Valkey cache or counter. Builds on PostgresNIO, swift-persistence, postgres-migrations and valkey-swift, with a schema per module and the signed-in user bound to each transaction. Not for SwiftData or Core Data in apps. Applies even when the user only says database, SQL or cache for a Swift server.
---

# Persistence

A module keeps its data in a Postgres schema of its own, behind repositories its use cases reach in one transaction. Row-level security confines what a signed-in user's transaction sees.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift, and the **architecture** skill when the repository's protocol or its commands are new.
- After the conversation is compacted, load this skill again.

## Roles

One database holds every module's schema. Each role has its own `PostgresClient`, and a process connects only as the roles it uses:

| Role | Connects in | Reaches |
|---|---|---|
| `<project>_owner` | `migrate` | Owns every schema and table; row-level security doesn't apply to it |
| `<project>_app` | `serve`, for visitors, users and administrators | What each table's policies let the bound user see |
| `<project>_identity` | `serve`, for signing in | Identity's tables, and reads `users`, before anyone is signed in |
| `<project>_service` | `worker` | Every user's rows, through each table's `service_all` policy |

- The deployment creates the roles once, with an SQL script the repository holds (`compose/postgres/init.sql`). The owner's default privileges let `_app` and `_service` use each new schema and table, so a migration grants only what `_identity` needs.
- Which role a use case runs as follows from its actor, in the **architecture** skill's who it acts for.

## Databases and scopes

- A use case reaches its repositories through a `Database`, whose `withTransaction` hands it a scope. A module has one scope, `PostgresLoansScope`, which adopts each use case's scope protocol, so a use case sees only the repositories its own scope lists.
- `serve` runs people's use cases on `UserIdentityPostgresDatabase`, `<Project>Postgres`'s wrapper. It reads `UserIdentity.current` and binds the user's id and role as the transaction's settings. The other roles use the plain `PostgresDatabase`.

## Examples

```swift
package import Loans
package import PersistencePostgres
package import PostgresNIO

/// One transaction, and the repositories built on its connection.
package struct PostgresLoansScope:
    PostgresScope,
    BorrowBookUseCaseScope,
    ListLoansUseCaseScope,
    LoanActivitiesScope
{
    package let loanRepository: any LoanRepository

    package init(connection: PostgresConnection) {
        self.loanRepository = PostgresLoanRepository(connection: connection)
    }
}
```

## Naming

| Kind | Name | Example |
|---|---|---|
| Schema | The module, lowercase | `loans` |
| Statement | What it does, with `By…` when a model is found two ways | `CreateLoanStatement`, `FindUserByEmailStatement` |
| Migration | What it changes; the module's ordered list is `<Module>Migrations` | `CreateLoansTable`, `EnableLoansRowLevelSecurity` |
| Policy | Whose rows it opens | `user_isolation`, `administrator_read`, `service_all` |
| Column | The property's snake_case; a stored date is a noun | `due_date`, `creation_date` |
| Index | `<table>_<columns>_idx`, made by `Create<Table><Columns>Index` | `loans_user_id_idx` |

## Checklists

### Change the schema

```
- [ ] A migration per change, appended to the module's list (postgres.md#migrations)
- [ ] A table of users' rows: row-level security, its policies and its index on user_id (postgres.md#row-level-security)
- [ ] An index for each query or policy that filters or sorts on a new column (postgres.md#indexes)
- [ ] The statements, the row's decoding and the repository (postgres.md#statements, postgres.md#repositories)
- [ ] The scope adopts each new use case's scope protocol
- [ ] A new table of people's data joins the account deletion workflow, unless the law says to keep it
- [ ] A cached value or a counter: valkey.md
- [ ] The delivery skill's Verify
```

## Gotchas

- A pooled connection that has carried a setting reads it as `''` later, and `''::uuid` is an error: each policy wraps it in `NULLIF(…, '')`.
- Policies combine with `OR`, so an administrator's own list returns everyone's rows on a table with `administrator_read`: a statement for a user's own rows names them in its `WHERE`.
- A `Codable` value type decodes from a column as JSON unless its `PostgresDecodable` initializer is written out ([statements](references/postgres.md#statements)).
- A nullable `Int` binds to a `BIGINT` column: bound with `nil` first, a prepared statement takes the column's type.

## References

| Reference | Read when |
|---|---|
| [postgres.md](references/postgres.md) | A policy, statement, repository, migration or index |
| [valkey.md](references/valkey.md) | A cache or a counter in Valkey |
