# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Add a command

```
- [ ] A subcommand of the executable, never an administrators' RPC, in Sources/X/<Command>/<Command>.swift (Commands)
- [ ] The system use case it runs (the architecture skill's system use cases), on the internal database, whose scope adopts the use case's scope
- [ ] Its operands as @Options, passed into the use case's input; a secret read from the file its configuration names
- [ ] run(): Configuration, Logging, Infrastructure and Composition, its client opened with PostgresClient.withClient (roots.md#a-short-lived-command)
- [ ] Its result in its log line and exit status; standard output only for a value the operator must read
- [ ] The delivery skill's Verify
```
