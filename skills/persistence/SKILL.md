---
name: persistence
description: Keeps Swift service data in Postgres and Valkey. Use when adding a table, a multi-tenant table and its row-level security policy, a database role, a migration, a Postgres repository or statement, a paged query, a Valkey repository for short-lived values, or tuning pools and timeouts. Builds on PostgresNIO, swift-persistence, postgres-migrations and valkey-swift, with a role per audience and the tenant bound per transaction. Not for SwiftData or Core Data in apps. Applies even when the user only says database, SQL or cache for a Swift service.
---

# Persistence

## Purpose

Decides how a service keeps its data in Postgres: the Postgres target, database roles, how they log in, connections and timeouts, row-level security and binding the tenant, organization tenants, repositories and statements, paged statements and migrations, and the short-lived values a service keeps in Valkey. Where a database lives and which service owns it are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' tenant table, its `loans_service` and `loans_internal` roles and `PostgresLoanRepository`; a branch's librarians and `ListBranchLoans` for an organization tenant; Identity's reset codes in Valkey.

## Naming

| Kind | Name | Example |
|---|---|---|
| Postgres scopes | `Postgres<X>Scope`, `Postgres<X>InternalScope`, `Postgres<X>WorkerScope` | `PostgresLoansScope` |
| Statement | What it does + `Statement` | `CreateLoanStatement`, `ActiveLoansByUserIDStatement` |
| Migration | What it changes; the ordered list `<Service>Migrations` | `CreateLoansTable`, `CreateLoansRLSPolicy`, `GrantServiceRolePrivileges` |
| Database, roles, policies | `<project>_<x>`; `<x>_owner`, `<x>_service`, `<x>_internal`, `<x>_worker`; `tenant_isolation`, `organization_isolation`, `everyone_read`, `<role>_all` | `bookshelf_loans`, `loans_service`, `internal_all` |
| Columns | The snake_case of the Swift property; a stored date is a noun, never `…At` | `creation_date` for `creationDate`, `due_date`; not `created_at` |
| Indexes unique while active | `<table>_active_<columns>_key` | `loans_active_user_id_book_id_key` |
| Tenant settings | `app.caller_user_id`; `app.caller_organization_id` for an organization tenant | |
| Valkey keys, ACL user | `<x>:<purpose>:<id>`; `<x>` | `identity:reset-code:<user id>`; `identity` |

## Troubleshooting

- The database owner bypasses row-level security: only `migrate` and `build-indexes` connect as it ([Postgres logins](references/transport.md#postgres-logins)).
- Policies combine with `OR`, so a session acting for a branch also sees the branch's rows in the caller's own queries: a caller's own read names the user in its `WHERE`, and a branch's read names the branch ([tenants](references/postgres.md#organization-tenants)).

## Prerequisites

- The **architecture** skill, whose targets and stack this skill builds on and whose repositories and scopes its adapters implement; the **executable** skill, whose composition roots build its clients; the **delivery** skill, whose Verify ends every change; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- Backups, point-in-time recovery and the database server's setup are outside this skill, as the **architecture** skill's out of scope lists.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [postgres.md](references/postgres.md) | A scope, statement, migration, index, policy or tenant table |
| [valkey.md](references/valkey.md) | A repository for short-lived values in Valkey |
| [transport.md](references/transport.md) | How a role logs in, pools and timeouts, Valkey's client, TLS and user |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **architecture** skill's Add a service and Add an operation run Change the schema, as does a change to the data alone. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Change the schema](references/checklists.md#change-the-schema) | A table, a column, an index, a policy or a short-lived value |
