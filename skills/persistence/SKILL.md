---
name: persistence
description: Stores a Swift service's data in Postgres. Use when adding a table, a multi-tenant table and its row-level security policy, a database role, a migration, a Postgres repository or statement, a paged query, or tuning pools and timeouts. Builds on PostgresNIO, swift-persistence and postgres-migrations, with a role per audience and the tenant bound per transaction. Not for SwiftData or Core Data in apps. Applies even when the user only says database or SQL.
---

# Persistence

## Purpose

Decides how a service keeps its data in Postgres: the Postgres target, database roles, connections and timeouts, row-level security and binding the tenant, organization tenants, repositories and statements, paged statements and migrations. Where a database lives and which service owns it are the **architecture** skill's, and so is Valkey.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' tenant table, its `loans_service` and `loans_internal` roles and `PostgresLoanRepository`; a branch's librarians and `ListBranchLoans` for an organization tenant.

## Troubleshooting

- The database owner bypasses row-level security: only `migrate` and `build-indexes` connect as it ([migrations](references/postgres.md#migrations)).
- Policies combine with `OR`, so a session acting for a branch also sees the branch's rows in the caller's own queries: a caller's own read names the user in its `WHERE`, and a branch's read names the branch ([tenants](references/postgres.md#organization-tenants)).

## Prerequisites

- The **architecture** skill, whose shapes, composition roots, stack and Verify this skill builds on, and the **code-style** skill, which every Swift file follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/swift_ci.sh` and `scripts/check_boundaries.sh` check what this skill's code must pass.

## Limitations

- Backups, point-in-time recovery and the database server's setup are outside this skill, as the **architecture** skill's out of scope lists.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [postgres.md](references/postgres.md) | A scope, statement, migration, policy or tenant table; pools |

## Instructions

This skill has no checklist of its own. The **architecture** skill's Add a service and Add an operation name it at their XPostgres lines: read [postgres.md](references/postgres.md) there, and finish with the **architecture** skill's Verify.
