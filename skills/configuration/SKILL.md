---
name: configuration
description: Configures Swift server processes. Use when adding a setting, an environment variable, a default value or a configuration key, writing a reader for a library's type or a policy, or deciding which values a deployment must set. Builds on swift-configuration, with environment variables over in-memory defaults, read only by the executable. Not for app settings or Xcode build configurations. Applies even when the user only says env var, config or settings.
---

# Configuration

The executable alone reads configuration. A root builds one `ConfigReader`, and everything below it takes typed values.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift.
- After the conversation is compacted, load this skill again.

## The reader

```swift
let config = ConfigReader(
    providers: [
        EnvironmentVariablesProvider(),
        InMemoryProvider(values: .defaults),
    ]
)
```

- Environment variables come first, so a deployment overrides a default key by key: `loans.maximumActiveLoans` is `LOANS_MAXIMUM_ACTIVE_LOANS`.
- Each command reads only the settings, passwords and secrets it uses.

## Defaults

`Configuration/InMemoryProvider+Defaults.swift` holds every value that's the same in most environments: ports, database and role names, mounted files' paths, the task queue, policies' values, public URLs.

```swift
extension Dictionary where Key == AbsoluteConfigKey, Value == ConfigValue {
    static var defaults: [AbsoluteConfigKey: ConfigValue] {
        return [
            "http.server.host": "0.0.0.0",
            "http.server.port": 8080,
            "jwt.publicKeyPath": "/run/secrets/jwt-public",
            "postgres.app.port": 5432,
            "postgres.app.database": "bookshelf",
            "postgres.app.user": "bookshelf_app",
            "postgres.app.tls.mode": "require",
            "temporal.worker.taskqueue": "bookshelf",
            "loans.maximumActiveLoans": 5,
            "loans.loanPeriodSeconds": 1_814_400,
        ]
    }
}
```

What differs in each environment, such as a host, a password or a provider's key, has no default, so a process that lacks one stops at startup and names the key. Each of these is in `.env.example`, `compose.yaml` and the README's table.

## Keys

| Scope | Holds |
|---|---|
| `<module>` | The module's policies: `loans.loanPeriodSeconds` |
| `postgres.<role>` | One role's connection: `postgres.app.host` |
| `temporal`, `http.server`, `jwt` | What the process has once |
| `<provider>` | A provider's client: `resend.apiKey` |

A key is dotted scopes with a lowerCamelCase leaf. A duration names its unit (`loanPeriodSeconds`), and a file's path ends in `Path`. A key that a library's reader reads keeps the library's spelling, such as `temporal.worker.taskqueue`.

## Readers

A library's own reader comes first. Once the package is resolved, look for one before writing any:

```
grep -rn "ConfigReader" .build/checkouts/<library>/Sources
```

- The root calls it on the scoped config: `try TemporalWorker.Configuration(configReader: config.scoped(to: "temporal"))`. One inside an `#if` needs that trait in `Package.swift`.
- Its keys are read from the initializer's body and the readers it calls, since the documentation can miss one: how each is spelled, which are required, and what the optional ones fall back to.
- Each required key has a default or a place in the deployment's settings. So does an optional key whose fallback is wrong for the backend.
- A property it doesn't read is a lone read in the root, set on the value it returns.

`ApplicationConfiguration(reader:)`, `TemporalClient.Configuration(configReader:)` and `TemporalWorker.Configuration(configReader:)` are such readers.

A policy, or a library's type that has none, gets an `init(config:)` in the executable's `Configuration/Type+ConfigReader.swift`, which documents and reads its keys:

```swift
extension LoanPolicy {
    /// How long a loan runs, and how many a member may hold.
    ///
    /// ## Configuration keys
    /// - `maximumActiveLoans` (int, required): the loans a member may hold at once.
    /// - `loanPeriodSeconds` (int, required): how long a loan runs.
    init(config: ConfigReader) throws {
        let maximumActiveLoans = try config.requiredInt(forKey: "maximumActiveLoans")
        let loanPeriod = try config.requiredInt(forKey: "loanPeriodSeconds", as: Duration.self)
        self.init(maximumActiveLoans: maximumActiveLoans, loanPeriod: loanPeriod)
    }
}
```

`PostgresClient.Configuration` is such a type. Each role's client reads these keys under its own scope, such as `postgres.app`:

```swift
extension PostgresClient.Configuration {
    /// How one database role connects.
    ///
    /// ## Configuration keys
    /// - `host`, `database`, `user` (string, required): the server and the role.
    /// - `port` (int, required): the server's port.
    /// - `password` (string, required, secret): the role's password.
    /// - `tls.mode` (string, required): `require` connects only over TLS, verifying the server's
    ///   certificate chain and that it names `host`; `disable` connects without TLS.
    /// - `tls.trustRootsPath` (string, optional, default: the system's trust roots): a PEM file of
    ///   the authorities that sign the server's certificate.
    init(config: ConfigReader) throws {
        let host = try config.requiredString(forKey: "host")
        let port = try config.requiredInt(forKey: "port")
        let database = try config.requiredString(forKey: "database")
        let user = try config.requiredString(forKey: "user")
        let password = try config.requiredString(forKey: "password", isSecret: true)
        let tlsMode = try config.requiredString(forKey: "tls.mode", as: TLSMode.self)

        var tlsConfiguration = TLSConfiguration.makeClientConfiguration()
        if let trustRootsPath = config.string(forKey: "tls.trustRootsPath") {
            tlsConfiguration.trustRoots = .file(trustRootsPath)
        }

        self.init(
            host: host,
            port: port,
            username: user,
            password: password,
            database: database,
            tls: tlsMode == .require ? .require(tlsConfiguration) : .disable
        )
    }

    /// What `tls.mode` may say.
    private enum TLSMode: String {
        case require
        case disable
    }
}
```

- The root scopes each: `try LoanPolicy(config: config.scoped(to: "loans"))`. A lone value for one argument is read in the root.
- Reads are `required…`, with the standard value in the defaults, so a malformed override fails at startup. A key with no standard value, such as `tls.trustRootsPath`, is an optional read, and its documentation says what leaving it out means.
- A password or an API key is read with `isSecret: true`. A signing key or a certificate is a file, and its setting the file's path (the **security** skill).

## Examples

A provider's client and the adapter over it, each from its own scope:

```swift
let resendClient = try ResendClient(config: config.scoped(to: "resend"))
let loanEmailSender = try ResendLoanEmailSender(client: resendClient, config: config.scoped(to: "email"))
```

## Checklists

### Add a setting

```
- [ ] Its key, in the scope of what it configures (Keys)
- [ ] Its reader: the library's own, with every key it reads accounted for; else the type's init(config:) with its documentation, or a lone read in the root (Readers)
- [ ] Its default, or its place in .env.example, compose.yaml and the README's table (Defaults)
- [ ] The delivery skill's Verify
```

## Gotchas

- A read with a default, `config.int(forKey:default:)`, returns the default when the supplied value is malformed, so a mistyped override runs silently.
- Hummingbird listens on `127.0.0.1` unless `http.server.host` says otherwise, so a container without it answers nobody.
- A library's reader may leave TLS or authentication off unless a key asks for it: read its documentation for the release the package resolves.
