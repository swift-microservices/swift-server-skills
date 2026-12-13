# The package

`Package.swift`, its settings, what each target links, and the stack.

## Contents
- Package.swift
- What each target links
- The stack
- Versions and traits

## Package.swift

```swift
// swift-tools-version: 6.4

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "bookshelf-server",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "bookshelf", targets: ["Bookshelf"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-configuration.git", from: "1.5.2", traits: []),
        // … one requirement per library a target imports
    ],
    targets: [
        // MARK: - Loans

        // What other modules and the gateway may use: use case protocols, inputs, errors, models.
        .target(
            name: "LoansCore",
            dependencies: [
                "BookshelfCore"
            ],
            swiftSettings: swiftSettings
        ),
        // The use cases, their scopes, the repository protocols and the loan's workflow with its ports.
        // Linked by the executable and Loans' adapters only.
        .target(
            name: "Loans",
            dependencies: [
                "BookshelfCore",
                "CatalogCore",
                "LoansCore",
                "UsersCore",
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Persistence", package: "swift-persistence"),
                .product(name: "Temporal", package: "swift-temporal-sdk"),
            ],
            swiftSettings: swiftSettings
        ),
        // … LoansPostgres and LoansResend, then each other module, Workflows, Gateway and the executable
    ],
    swiftLanguageModes: [.v6]
)
```

- The targets are grouped under a `MARK` per module, shared targets first and the executable last. A comment on each says what it holds and who links it.
- The tools version is the newest Swift release, and `platforms` the floor the dependencies need.
- Every target takes the same `swiftSettings`.
- A target lists every target and product its files import, including one it already reaches through another.
- A target joins `Package.swift` with its first source file, since SPM refuses an empty one.

## What each target links

| Target | Products |
|---|---|
| `XCore` | None beyond `<Project>Core`, unless callers pass a library's types |
| `X` | `Logging`, `Persistence`; with workflows `Temporal`, and `GRPCCore` for the `RPCError` a Temporal call throws |
| `XPostgres` | `PersistencePostgres`, `PostgresNIO`, `PostgresMigrations`, `AsyncAlgorithms`, `Logging` |
| `X<Technology>` | Its SDK, and `NIOPosix` for work on `NIOThreadPool` |
| `Gateway` | `Hummingbird`, `HummingbirdAuth`, `AuthenticationHummingbird`, `Authentication`, `OperationContext`, `OpenAPIRuntime` with the `OpenAPIGenerator` plugin, `HTTPTypes`, `Logging` |
| `<Project>` | The clients it builds, `Configuration`, `ArgumentParser`, `ServiceLifecycle`, `UnixSignals`, `OTel`, `SystemMetrics` |

`X` links a library when the module commits to it as a framework, as it does to `Temporal`, `Persistence` and `Logging`. A database, a provider or a hashing library sits behind a protocol an adapter implements.

## The stack

| Concern | Library |
|---|---|
| HTTP | [hummingbird](https://github.com/hummingbird-project/hummingbird), [hummingbird-auth](https://github.com/hummingbird-project/hummingbird-auth), [swift-openapi-generator](https://github.com/apple/swift-openapi-generator) for the schema types |
| Transactions | [swift-persistence](https://github.com/swift-microservices/swift-persistence) and [swift-persistence-postgres](https://github.com/swift-microservices/swift-persistence-postgres): `Database`, `PostgresDatabase`, `PostgresSettings` |
| Postgres | PostgresNIO, [postgres-migrations](https://github.com/hummingbird-project/postgres-migrations) |
| Cache and counters | [valkey-swift](https://github.com/valkey-io/valkey-swift) |
| Durable work | [swift-temporal-sdk](https://github.com/apple/swift-temporal-sdk), with [grpc-swift-nio-transport](https://github.com/grpc/grpc-swift-nio-transport) for its connection |
| Who is asking | [swift-authentication](https://github.com/swift-microservices/swift-authentication), its [JWT](https://github.com/swift-microservices/swift-authentication-jwt) and [Hummingbird](https://github.com/swift-microservices/swift-authentication-hummingbird) packages, [swift-operation-context](https://github.com/swift-microservices/swift-operation-context) |
| Settings | [swift-configuration](https://github.com/apple/swift-configuration) |
| Running | [swift-argument-parser](https://github.com/apple/swift-argument-parser), [swift-service-lifecycle](https://github.com/swift-server/swift-service-lifecycle) |
| Telemetry | [swift-log](https://github.com/apple/swift-log), [swift-otel](https://github.com/swift-otel/swift-otel), [swift-system-metrics](https://github.com/apple/swift-system-metrics) |
| TLS | [swift-nio-extras](https://github.com/apple/swift-nio-extras), for `TimedCertificateReloader` |
| Digests and randomness | [swift-crypto](https://github.com/apple/swift-crypto) |
| A provider with no SDK | [async-http-client](https://github.com/swift-server/async-http-client) |

A managed service that speaks one of these protocols keeps the stack, such as a hosted Postgres or Temporal Cloud.

## Versions and traits

- Each requirement starts at the library's latest release: `from:` at 1.0 and later, `.upToNextMinor(from:)` below. `Package.resolved` is committed.
- Traits keep a library to what's used: `traits: []` for swift-configuration and swift-openapi-runtime, `["ConfigurationSupport"]` for hummingbird, `["OTLPHTTP"]` for swift-otel.
- A library the stack leaves open is found as [plan.md](plan.md#building-the-established-way) gives it, and goes in an adapter target.
