# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Change the schema

```
- [ ] A new service: a scope per role it declares (postgres.md#database-roles), and a migration granting each role its privileges, which a monolith's deployment grants instead (postgres.md#migrations)
- [ ] A migration per change in Migrations/<Area>/, in XPostgres' ordered list, usable by the image before it (postgres.md#migrations)
- [ ] A tenant table: row-level security and its policies, the internal and worker roles' too (postgres.md#row-level-security)
- [ ] An index under each column a policy or a list filters on; on a table that holds rows, built concurrently by build-indexes (postgres.md#migrations)
- [ ] The statements and the repository's methods; a state change is one conditional write (postgres.md#repositories-and-statements)
- [ ] A list's statement pages by number or by key (postgres.md#paged-statements)
- [ ] The scopes of the roles that run it adopt the use cases' scopes (postgres.md#database-roles)
- [ ] A short-lived value: its key, its expiry and its repository in XValkey (valkey.md)
- [ ] The delivery skill's Verify
```
