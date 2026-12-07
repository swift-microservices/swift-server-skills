# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it. In a modular monolith the executable is the one package's, and each root holds every module's sections ([monolith.md](monolith.md)).

## Add the executable

```
- [ ] Sources/X: the commands the plan names, serve by default, migrate, build-indexes and the worker group's run (Commands)
- [ ] Migrations over XPostgres' ordered lists, and Migrate as the owner (the persistence skill's migrations)
- [ ] Each long-running root's sections in order, each use case on its audience's database (The composition root, roots.md#serves-root, roots.md#the-workers-root)
- [ ] Every component in the root's one ServiceGroup, in dependency order (The ServiceGroup)
- [ ] Run the configuration skill's Add a setting for each setting
- [ ] Run the observability skill's Instrument a process
- [ ] Run the security skill's Secure a process
- [ ] The delivery skill's Verify
```

## Add a command

```
- [ ] A subcommand of the executable, never an administrators' RPC, in Sources/X/<Command>/<Command>.swift (Commands)
- [ ] The system use case it runs (the architecture skill's system use cases), on the internal database, whose scope adopts the use case's scope
- [ ] Its operands as @Options, passed into the use case's input; a secret read from the file its configuration names
- [ ] run(): Configuration, Logging, Infrastructure and Composition, its work inside withLogger(logger) and its client opened with PostgresClient.withClient (roots.md#a-short-lived-command)
- [ ] Its result in its log line and exit status; standard output only for a value the operator must read
- [ ] The delivery skill's Verify
```
