---
name: configuration
description: Configures Swift server processes. Use when adding a setting, an environment variable, a default value or a configuration key, writing a reader for a library or a policy, or deciding which values a deployment must set. Builds on swift-configuration, with environment variables over in-memory defaults and every value read in a composition root. Not for app settings or Xcode build configurations. Applies even when the user only says env var, config or settings.
---

# Configuration

## Purpose

Decides how a process reads its configuration: the one `ConfigReader` each composition root builds, its providers, the defaults a deployment overrides, the readers that turn keys into typed values, and the keys' names. Which roots read it, and in which section, are the **executable** skill's; how a secret reaches the process is the **security** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `InMemoryProvider.applicationDefaults`, `LoanPolicy+ConfigReader.swift`, and the readers `bookshelf-core` shares.

## Providers

swift-configuration reads every value through one `ConfigReader`, built first in each root; the one exception is the OpenTelemetry variables swift-otel reads itself (the **observability** skill's backend). Nothing below a root reads configuration: the code below it takes typed values that readers build.

- Providers in order: `EnvironmentVariablesProvider()`, then `InMemoryProvider.applicationDefaults`. A value a command also takes as an option goes into an `InMemoryProvider` of the parsed options at the front. A secret is a file whose path is a key, unless the **security** skill's secrets allows an environment variable.

## Defaults

`Configuration/InMemoryProvider+ApplicationDefaults.swift` holds the deployment's layout, which environment variables override key by key:

```swift
import Configuration

extension InMemoryProvider {
    static var applicationDefaults: Self {
        .init(values: [
            "grpc.server.host": "0.0.0.0",
            "grpc.server.port": 50051,
            "grpc.server.hostname": "loans",
            "grpc.catalog.port": 50051,
            "tls.certificatePath": "/run/tls/cert.pem",
            "jwt.publicKeyPath": "/run/jwt/public.pem",
            "postgres.db": "bookshelf_loans",
            "postgres.service.user": "loans_service",
            "temporal.client.namespace": "bookshelf-loans",
            "temporal.worker.namespace": "bookshelf-loans",
            "temporal.worker.taskqueue": "loans",
            "loans.maximumActiveLoans": 5,
            // … every other mount path, port, role name and policy value the same way
        ])
    }
}
```

- Defaults hold mount paths, ports, an upstream's included, the database's name, role names, the Temporal namespace, task queues and policies' standard values. Never a secret, and never a host of another system: those are required, so a missing one fails at startup with the key's name.

## Readers

A root reads as a list of scopes and readers: each type it configures is built by an initializer over a `ConfigReader` scoped to that type's keys, `let tlsConfig = config.scoped(to: "tls")`, then `TimedCertificateReloader.Configuration(config: tlsConfig)`. Required keys and validation live in the reader, never in the root.

- A library's own reader comes first, read from its source for the release the package resolves; where it has none, the project writes `init(config: ConfigReader)` in `Type+ConfigReader.swift`, and `<project>-core` holds the readers every executable shares ([readers](references/readers.md)).

## Keys

| Kind | Name | Example |
|---|---|---|
| Configuration keys | Dotted scopes with lowerCamelCase leaves; a duration names its unit, and a file's path ends in `Path` | `grpc.server.port`, `postgres.service.user`, `tls.refreshIntervalSeconds`, `jwt.publicKeyPath` |

- Environment variables derive from the keys: `postgres.service.user` is `POSTGRES_SERVICE_USER`, `tls.refreshIntervalSeconds` is `TLS_REFRESH_INTERVAL_SECONDS`.
- A duration's key names its unit and reads as a `Duration`: `config.int(forKey: "refreshIntervalSeconds", as: Duration.self, default: .seconds(60))`.
- In a modular monolith a module's keys are a service's, under a scope named for it: its sections of a root read `config.scoped(to: "loans")`, so `loans.postgres.service.user` is `LOANS_POSTGRES_SERVICE_USER`. What the process holds once stays at the root: `http.server`, `jwt` and the connection to Temporal.

## Troubleshooting

- A read with a default returns the default when the supplied value is malformed, so a mistyped override runs silently on the standard value; a setting that governs security or a business rule uses a throwing read ([a reader the project writes](references/readers.md#a-reader-the-project-writes)).
- A library's reader may leave TLS or authentication off, and the process then connects in the clear without an error; the root sets it on the value the reader returns ([a library's reader](references/readers.md#a-librarys-reader)).

## Prerequisites

- The **executable** skill, whose composition roots are the only code that reads configuration, and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/check_boundaries.sh` reports configuration imported outside the executable, the **code-style** skill's `scripts/check_style.sh` configuration read outside a reader, and the **delivery** skill's Verify builds and tests.

## Limitations

- Where each environment sets its values is the deployment's, as the **delivery** skill's deployment contract gives it.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [readers.md](references/readers.md) | Scoping a reader in a root, wiring a library's reader, writing `Type+ConfigReader.swift`, or the keys the shared readers require |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **executable** skill's Add the executable and the **architecture** skill's Add an operation run Add a setting. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Add a setting](references/checklists.md#add-a-setting) | A value an operator or a deployment sets |
