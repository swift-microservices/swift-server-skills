# Readers

How keys become typed values. The pattern is swift-configuration's own, from its guides [Configuring applications](https://swiftpackageindex.com/apple/swift-configuration/documentation/configuration/configuring-applications) and [Configuring libraries](https://swiftpackageindex.com/apple/swift-configuration/documentation/configuration/configuring-libraries): this file holds the parts of them a service uses, and what this architecture adds. The rest, such as its reader methods and access reporting, is in the library's [documentation](https://swiftpackageindex.com/apple/swift-configuration/documentation/configuration). Where a root reads them is the **executable** skill's composition root.

## In a root

From Configuring applications:

- The root builds one `ConfigReader` over its providers (`SKILL.md`'s Providers), and configures each component from a reader scoped to that component's keys, so a reader's keys are relative to the scope it's given:

```swift
let loansConfig = config.scoped(to: "loans")
let policy = try LoanPolicy(config: loansConfig)
```

- Two instances of one component take two scopes over the same reader: `grpc.catalog` and `grpc.identity` each configure an upstream's transport through `HTTP2ClientTransport.Posix.Config(config:)`.

## A library's reader

- A library's own reader comes first, with the key names the library chose: Hummingbird's `ApplicationConfiguration(reader:)`, from its `ConfigurationSupport` trait; swift-temporal-sdk's `TemporalClient.Configuration(configReader:)` and `TemporalWorker.Configuration(configReader:)`, which require their keys up front (the **temporal** skill's readers' keys); valkey-swift's `ValkeyClientConfiguration(configReader:)`.
- Before wiring a library, read its reader's source for the release the package resolves: the keys it reads, which of them it requires, and its defaults. Each required key gets a value in the defaults or from the deployment. A reader that leaves security off, such as TLS or authentication, gets it from the root, set on the value the reader returns, as the **security** skill's trust model requires.

## A reader the project writes

Where a library has no reader, the project writes one, in the three steps of Configuring libraries:

1. The configuration is a type of its own, whose initializer takes explicit values: `LoanPolicy(maximumActiveLoans:loanPeriod:)`.
2. An extension adds a convenience initializer over a reader, `init(config: ConfigReader)`, in `Type+ConfigReader.swift`.
3. The initializer reads each value from the reader, and its doc comment lists them under `## Configuration keys`: each key's name, its type, whether it's required, its default, and which name a secret's file.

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

What this architecture adds:

- The reader lives in `<project>-core` when every executable needs it ([the shared readers](#the-shared-readers)), and in the executable's `Configuration/` otherwise: a policy's (`LoanPolicy+ConfigReader.swift`), or a provider client's as an extension on the provider target's type (`ResendNoticeSender+ConfigReader.swift`), since a provider target never reads configuration.
- A reader maps keys to values and nothing else: it takes no `Logger` and no callback. The root sets those on the value the reader returns, as Serve does (the **executable** skill's composition root): `var certificateReloaderConfiguration = try TimedCertificateReloader.Configuration(config: tlsConfig)`, then its `logger` and `onCertificateLoadFailed`.
- A read with a default also returns the default when the supplied value is malformed. A setting that governs security or a business rule (`LoanPolicy`) uses a throwing read, with its standard value in the defaults, so a bad override fails startup.
- A secret read from a key, where the **security** skill's secrets allows one, takes `isSecret: true`, which keeps its value out of what the library reports; a secret's file path is no secret.

## The shared readers

Readers every executable shares are `<Project>Transport`'s and `<Project>Persistence`'s, under these keys, relative to the scopes the roots give them, each with its tuning keys defaulted:

| Reader | Scopes | Required keys |
|---|---|---|
| `TimedCertificateReloader.Configuration(config:)` | `tls`, and any pair the plan's answers add | `certificatePath`, `privateKeyPath` |
| The server's and the client's `TransportSecurity.mTLS(config:certificateReloader:)` | `tls` | `trustRootsPath` |
| `HTTP2ServerTransport.Posix.Config(config:)` | `grpc.server` | None: connection age, keepalive and concurrent calls are tuning (the **grpc** skill's transports) |
| `HTTP2ClientTransport.Posix.Config(config:)`, `ServiceConfig(config:)` | `grpc.<upstream>` | None: keepalive and the deadline are tuning, with round-robin balancing (the **grpc** skill's transports) |
| `JWTAuthenticator<UserIdentity>(config:)` | `jwt` | `publicKeyPath` (the **authentication** skill's signing keys) |
| `PostgresClient.Configuration(config:role:)` | `postgres` | `host`, `port`, `db`, `<role>.user`, and the keys the plan's answer on logins and TLS adds; the pool and timeouts are tuning (the **persistence** skill's connections and timeouts) |

- A `<project>-core` reader requires every value a deployment sets, such as a path, host, port or user, and defaults only tuning; the executable's defaults hold the deployment's values.
