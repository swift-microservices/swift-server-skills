---
name: configuration
description: Configures Swift server processes. Use when adding a setting, an environment variable, a default value or a configuration key, writing a reader for a library or a policy, or deciding which values a deployment must set. Builds on swift-configuration, with environment variables over in-memory defaults and every value read in a composition root. Not for app settings or Xcode build configurations. Applies even when the user only says env var, config or settings.
---

# Configuration

## Purpose

Decides how a process reads its configuration: the one `ConfigReader` each composition root builds, its providers, the defaults a deployment overrides, the readers that turn keys into typed values, and the keys' names. Which roots read it, and in which section, are the **lifecycle** skill's; how a secret reaches the process is the **security** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `InMemoryProvider.applicationDefaults`, `LoanPolicy+ConfigReader.swift`, and the readers `bookshelf-core` shares.

## Providers

swift-configuration reads every value through one `ConfigReader`, built first in each root; the one exception is the OpenTelemetry variables swift-otel reads itself (the **observability** skill's tracing). Nothing below a root reads configuration: the code below it takes typed values that readers build.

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

- A library's own reader comes first, with the key names the library chose: Hummingbird's `ApplicationConfiguration(reader:)`, from its `ConfigurationSupport` trait; swift-temporal-sdk's `TemporalClient.Configuration(configReader:)` and `TemporalWorker.Configuration(configReader:)`, which require their keys up front (the **temporal** skill's readers' keys); valkey-swift's `ValkeyClientConfiguration(configReader:)`.
- Before wiring a library, read its reader's source for the release the package resolves: the keys it reads, which of them it requires, and its defaults. Each required key gets a value in the defaults or from the deployment. A reader that leaves security off, such as TLS or authentication, gets it from the root, set on the value the reader returns, as the **security** skill's trust model requires.
- Where a library has no reader, the project writes one: a convenience initializer, `init(config: ConfigReader)`, in `Type+ConfigReader.swift`. It lives in `<project>-core` when every executable needs it (the table below), and in the executable's `Configuration/` otherwise: a policy's (`LoanPolicy+ConfigReader.swift`), or a provider client's as an extension on the provider target's type (`ResendNoticeSender+ConfigReader.swift`), since a provider target never reads configuration.

```swift
import Configuration
import LoansCore

extension LoanPolicy {
    /// The lending rules operators tune.
    ///
    /// ## Configuration keys
    /// - `maximumActiveLoans` (int, required): the loans a member may hold at once.
    /// - `loanPeriodDays` (int, required): how long a loan runs.
    init(config: ConfigReader) throws {
        let maximumActiveLoans = try config.requiredInt(forKey: "maximumActiveLoans")
        let loanPeriodDays = try config.requiredInt(forKey: "loanPeriodDays")
        let loanPeriodSeconds = loanPeriodDays * 86_400
        let loanPeriod = Duration.seconds(loanPeriodSeconds)
        self.init(maximumActiveLoans: maximumActiveLoans, loanPeriod: loanPeriod)
    }
}
```

- A reader maps keys to values and nothing else: it takes no `Logger` and no callback. The root sets those on the value the reader returns, as Serve does (the **lifecycle** skill's composition root): `var certificateReloaderConfiguration = try TimedCertificateReloader.Configuration(config: tlsConfig)`, then its `logger` and `onCertificateLoadFailed`.
- A read with a default also returns the default when the supplied value is malformed. A setting that governs security or a business rule (`LoanPolicy`) uses a throwing read, with its standard value in the defaults, so a bad override fails startup.
- A reader's doc comment lists its keys, their types and defaults, and which name a secret's file.
- Readers every executable shares are `<Project>Transport`'s and `<Project>Persistence`'s, under these keys, relative to the scopes the roots give them, each with its tuning keys defaulted:

| Reader | Scopes | Required keys |
|---|---|---|
| `TimedCertificateReloader.Configuration(config:)` | `tls`, and any pair the plan's answers add | `certificatePath`, `privateKeyPath` |
| The server's and the client's `TransportSecurity.mTLS(config:certificateReloader:)` | `tls` | `trustRootsPath` |
| `HTTP2ServerTransport.Posix.Config(config:)` | `grpc.server` | None: connection age, keepalive and concurrent calls are tuning (the **grpc** skill's transports) |
| `HTTP2ClientTransport.Posix.Config(config:)`, `ServiceConfig(config:)` | `grpc.<upstream>` | None: keepalive and the deadline are tuning, with round-robin balancing (the **grpc** skill's transports) |
| `JWTAuthenticator<UserIdentity>(config:)` | `jwt` | `publicKeyPath` (the **authentication** skill's signing keys) |
| `PostgresClient.Configuration(config:role:)` | `postgres` | `host`, `port`, `db`, `<role>.user`, and the keys the plan's answer on logins and TLS adds; the pool and timeouts are tuning (the **persistence** skill's connections and timeouts) |

- A `<project>-core` reader requires every value a deployment sets, such as a path, host, port or user, and defaults only tuning; the executable's defaults hold the deployment's values.

## Keys

| Kind | Name | Example |
|---|---|---|
| Configuration keys | Dotted scopes with lowerCamelCase leaves; a duration names its unit, and a file's path ends in `Path` | `grpc.server.port`, `postgres.service.user`, `tls.refreshIntervalSeconds`, `jwt.publicKeyPath` |

- Environment variables derive from the keys: `postgres.service.user` is `POSTGRES_SERVICE_USER`, `tls.refreshIntervalSeconds` is `TLS_REFRESH_INTERVAL_SECONDS`.
- A duration's key names its unit and reads as a `Duration`: `config.int(forKey: "refreshIntervalSeconds", as: Duration.self, default: .seconds(60))`.

## Troubleshooting

- A read with a default returns the default when the supplied value is malformed, so a mistyped override runs silently on the standard value; a setting that governs security or a business rule uses a throwing read ([readers](#readers)).
- A library's reader may leave TLS or authentication off, and the process then connects in the clear without an error; the root sets it on the value the reader returns ([readers](#readers)).

## Prerequisites

- The **lifecycle** skill, whose composition roots are the only code that reads configuration, and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/check_boundaries.sh` reports configuration imported outside the executable, the **code-style** skill's `scripts/check_style.sh` configuration read outside a reader, and the **delivery** skill's Verify builds and tests.

## Limitations

- Where each environment sets its values is the deployment's, as the **delivery** skill's deployment contract gives it.

## Instructions

Copy the checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. A line naming a sibling skill loads that skill when the line is reached, since its rules aren't in this skill.

### Add a setting

A value an operator or a deployment sets.

```
- [ ] The key, named as Keys gives it, in the scope of the type it configures
- [ ] Its reader: the library's own, read from its source for the resolved release, or Type+ConfigReader.swift with its keys in its doc comment (Readers)
- [ ] A deployment's layout or a tuning value in InMemoryProvider.applicationDefaults; a host of another system or a secret left required (Defaults)
- [ ] A secret as a file whose path is the key (the security skill's secrets)
- [ ] The value built in the root's section for its type, and passed down as a typed value (the lifecycle skill's composition root)
- [ ] The delivery skill's Verify
```
