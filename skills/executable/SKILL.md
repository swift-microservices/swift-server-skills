---
name: executable
description: Wires and runs a Swift server's executable. Use when adding a command or subcommand, a composition root, a serve process or worker, a migrate or other one-off command, graceful shutdown, or a long-running component. Builds on swift-argument-parser and swift-service-lifecycle, with every long-lived component in one ServiceGroup per process. Not for app launch or scene lifecycles. Applies even when the user only says main, entry point or shutdown.
---

# Executable

One executable runs the whole backend. Each command is a composition root: it reads configuration, builds every module and runs one `ServiceGroup`.

## Instructions

- Copy the task's [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift, and each other skill a line names as that line starts.
- After the conversation is compacted, load this skill again.

## Commands

| Command | Runs | Scales |
|---|---|---|
| `<project> serve`, the default | The HTTP API over every module's use cases | With requests |
| `<project> worker run` | Every module's workflows and activities | With background work |
| `<project> migrate` | Every module's pending migrations as the owner, then exits | One process, before the others on each deploy |

- All three come from one image. What one replica starts another can finish, since state lives in Postgres and Temporal.
- A one-off job an operator runs, such as a repair, is another subcommand: it takes its operands as `@Option`s, opens its client with `PostgresClient.withClient`, runs one system use case and returns.

## A composition root

A root's `run()` goes under `MARK`s, in this order:

1. **Configuration**: the one `ConfigReader` (the **configuration** skill).
2. **Observability**: the telemetry backend, then the logger (the **observability** skill). Everything after runs inside `withLogger(logger)`.
3. **Infrastructure**: keys, a `PostgresClient` per role, the Temporal client, providers' clients.
4. **Composition**: a part per module, with its databases, policies, use cases, and the controllers or activity containers that hold them.
5. **The router** in `serve`, **the worker** in `worker run`.
6. **Lifecycle**: the `ServiceGroup`.

- A root only reads, builds and runs. It's the only code that constructs a concrete type of another target.
- Bind what several parts share; build a use case one controller takes inside its initializer.
- A database is named for its module (`loansDatabase`), and one on the identity role starts with `signIn` (`signInUsersDatabase`).
- A comment says which role a group of use cases runs as when it isn't the module's usual one, since that choice is the authorization design.
- Wiring both commands need is written in each.

## The ServiceGroup

- Every component with a `run()` is in the root's one group: clients, reloaders, the application, the worker.
- Services start in order and stop in reverse: observability first, so it flushes last, then what others depend on, and the application or the worker last.
- `gracefulShutdownSignals: [.sigterm, .sigint]`, and running the group is the root's last line.
- `HTTPClient.shared` is borrowed for the life of the process and joins no group.

## Examples

```swift
let serviceGroup = ServiceGroup(
    services: [
        otelLogging.service,
        otelMetricsAndTraces,
        SystemMetricsMonitor(logger: logger),
        temporalCertificateReloader,
        appPostgresClient,
        identityPostgresClient,
        temporalClient,
        application,
    ],
    gracefulShutdownSignals: [.sigterm, .sigint]
)

try await serviceGroup.run()
```

## Checklists

### Add the executable

```
- [ ] The command and its subcommands: Serve by default, Worker with Run, Migrate (roots.md)
- [ ] Each root's sections in order, its components in one ServiceGroup
- [ ] Run the configuration skill's Add a setting for each setting
- [ ] Run the observability skill's Instrument a process
- [ ] Run the security skill's Secure a connection for each one
- [ ] The delivery skill's Verify
```

### Add a command

```
- [ ] Its file, <Command>/<Command>.swift, and its place among the subcommands
- [ ] Its sections; only the passwords and secrets it uses; its logs on standard output
- [ ] The system use case it runs, and the role it runs as
- [ ] The delivery skill's Verify
```

## Gotchas

- A client left out of the `ServiceGroup` never connects, and its calls hang.
- A server listed before the clients it uses outlives them at shutdown, so its last requests fail.
- Migrations take no lock: two processes migrating at once corrupt each other's run.

## References

| Reference | Read when |
|---|---|
| [roots.md](references/roots.md) | Writing or reviewing the command, or the serve, worker or migrate root |
