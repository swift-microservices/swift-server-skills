---
name: persistence
description: Keeps Swift service data in Postgres and Valkey. Use when adding a table, a multi-tenant table and its row-level security policy, a database role, a migration, a Postgres repository or statement, a paged query, a Valkey repository for short-lived values, or tuning pools and timeouts. Builds on PostgresNIO, swift-persistence, postgres-migrations and valkey-swift, with a role per audience and the tenant bound per transaction. Not for SwiftData or Core Data in apps. Applies even when the user only says database, SQL or cache.
---

# Persistence

## Purpose

Decides how a service keeps its data in Postgres: the Postgres target, database roles, how they log in, connections and timeouts, row-level security and binding the tenant, organization tenants, repositories and statements, paged statements and migrations, and the short-lived values a service keeps in Valkey. Where a database lives and which service owns it are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' tenant table, its `loans_service` and `loans_internal` roles and `PostgresLoanRepository`; a branch's librarians and `ListBranchLoans` for an organization tenant; Identity's reset codes in Valkey.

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
| [valkey.md](references/valkey.md) | A repository for short-lived values in Valkey |
| [transport.md](references/transport.md) | How a role logs in, pools and timeouts, Valkey's client, TLS and user |

## Instructions

This skill has no checklist of its own. The **architecture** skill's Add a service and Add an operation name it at their XPostgres and XValkey lines: read [postgres.md](references/postgres.md) or [valkey.md](references/valkey.md) there, and finish with the **architecture** skill's Verify.
