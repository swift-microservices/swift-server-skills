---
name: executable
description: Wires and runs a Swift server's executable. Use when adding a command or subcommand, a composition root, a serve process or worker, a short-lived command such as a migration, repair or backfill, graceful shutdown, or a long-running component of the service's own. Builds on swift-argument-parser and swift-service-lifecycle, with every long-lived component in one ServiceGroup per process. Not for app launch or scene lifecycles. Applies even when the user only says main, entry point or shutdown.
---

# Executable

## Purpose

Decides how a service's executable starts, wires and stops its processes: its commands, the composition root each command runs and the order of its sections, and the `ServiceGroup` that runs every long-lived component and shuts it down. What the executable target may import is the **architecture** skill's; what a root reads, logs and reports, the **configuration** and **observability** skills'; the gateway's root, the **hummingbird** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `loans` command, its `Serve` root, its `Migrate` command, and `loans worker run`.

## Commands

- One executable per service, its command named for the service in lowercase. `serve` is the default subcommand. A modular monolith has one for the whole backend, named for the project, whose commands each run every module ([a monolith's roots](references/monolith.md)).
- `migrate` applies pending migrations as the owner and exits (the **persistence** skill's migrations): a short-lived command, which each deploy runs before serve and the worker start (the **delivery** skill's deployment contract).
- `build-indexes`, a short-lived command, builds the indexes XPostgres lists for building concurrently, as the owner. An operator runs it after the deploy that lists a new index, so a build that takes minutes holds up no deploy.
- A service with workflows or events (the **events** skill's worker) adds the group `worker`, whose default subcommand `run` starts its background work, the Temporal worker, the relay and the event consumers: `loans worker run`. The serve process and the worker are separate processes from one image.
- An operation only an operator runs, such as a repair, a backfill or a one-off export, is a short-lived command, a subcommand of the executable. Its `run()` has the Configuration, Logging, Infrastructure and Composition sections: it opens its client with `PostgresClient.withClient(configuration:logger:operation:)`, as migrations do, runs its use case inside, and returns.
- A short-lived command's operands, such as whom it acts on, are its `@Option`s and go into the use case's input. It reports through its log line and exit status, and prints to standard output only a value the operator must read.
- Any other short-lived command connects as `<x>_internal`, since no caller is bound, and reads a secret from the file its configuration names (the **security** skill's secrets).

## The composition root

- Each command's `run()` is a composition root: the only code that reads configuration, constructs concrete types and runs them.
- A root builds its `ConfigReader` and all its wiring inline, in its own `run()`, so each command reads whole on its own. The duplication between subcommands, such as the clients Serve and the worker both build, is expected.
- **Configuration, Observability, Infrastructure, Composition, the server, Lifecycle**: every long-running root has these sections, in this order: the server is `gRPC` in a service's root, `Worker` in the worker's and `Router` and `Hummingbird` in the gateway's, and a monolith's serve has the gateway's, after `gRPC` over in-process gRPC ([a monolith's roots](references/monolith.md)). The sections after Observability run inside `withLogger(logger)` (the **observability** skill's logging). A short-lived command's are in [commands](#commands).
- Infrastructure builds what talks to the outside: certificate reloaders, database clients per role, upstream clients, the authenticator, the Temporal and Valkey clients.
- Composition builds the application from them: a `PostgresDatabase` per role, adapters for Core's ports, use cases, and the services that hold them. A comment says which database each audience's use cases run on, since that choice is the authorization design.
- The use cases that start workflows take what the **temporal** skill's starting a run names.
- Each use case is a `let` named like the property that holds it, on the database its audience requires; the service then takes the names. Every value in a root is built this way (the **code-style** skill's build, then call).

## The ServiceGroup

A root runs its long-lived components in one `ServiceGroup`, which starts them and shuts them down in order.

- Every owned component with a `run()` is in the root's one `ServiceGroup`: `PostgresClient`, `ValkeyClient`, `GRPCClient` and `GRPCServer` (through `GRPCServiceLifecycle`), Hummingbird's `Application`, `TimedCertificateReloader`, `TemporalClient`, `TemporalWorker`, `OutboxRelay`, and the events' driver's clients and subscribers, such as `KafkaProducer`, `KafkaConsumer` and `KafkaEventSubscriber`.
- `TimedCertificateReloader` is a `Service` itself and joins the group as it is.
- Order is dependency order: the observability service first, so it flushes last, then certificate reloaders, database clients, upstream and Valkey clients, the Temporal client, and the server, application or worker last, so it drains before the clients it uses close.
- `gracefulShutdownSignals: [.sigterm, .sigint]`, from `UnixSignals`. Running the group is the root's last line.
- A process-wide singleton a library owns, such as `HTTPClient.shared` or `NIOThreadPool.singleton`, is borrowed for the life of the process, and a comment says so.
- A long-running component of the service's own is a `Service` whose `run()` returns on graceful shutdown: its loop iterates `sequence.cancelOnGracefulShutdown()`, or wraps its work in `withGracefulShutdownHandler`.

## Troubleshooting

- A component left out of the `ServiceGroup` never runs: a `GRPCClient` or `PostgresClient` never connects, and its calls hang ([the ServiceGroup](#the-servicegroup)).
- A server listed before the clients it uses outlives them at shutdown, so its last calls fail on closed clients ([the ServiceGroup](#the-servicegroup)).
- A `Service` of the service's own whose `run()` ignores graceful shutdown holds the group until the platform kills the process ([the ServiceGroup](#the-servicegroup)).

## Prerequisites

- The **configuration** skill, which builds the values a root reads; the **observability** skill, whose backend the Observability section bootstraps; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/check_boundaries.sh` checks what the executable alone may do, and the **delivery** skill's Verify builds and tests.

## Limitations

- What runs a command, the platform's start command and the deploy's order, is the **delivery** skill's deployment contract.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [roots.md](references/roots.md) | Writing or reviewing the command, a short-lived command's root, Serve's root or the worker's |
| [monolith.md](references/monolith.md) | Writing or reviewing a modular monolith's roots |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its Verify item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **architecture** skill's Add a service runs Add the executable. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Add the executable](references/checklists.md#add-the-executable) | A service's executable: its commands, roots and ServiceGroup |
| [Add a command](references/checklists.md#add-a-command) | A short-lived operation an operator runs, such as a repair, a backfill or a one-off export |
