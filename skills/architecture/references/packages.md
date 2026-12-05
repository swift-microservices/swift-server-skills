# Packages

The targets inside a service's package, how they depend on each other, its `Package.swift`, and the project's shared packages.

## Contents
- The targets of a service
- What Core may link
- Package.swift template
- Swift settings
- Traits and Foundation
- Folder layout
- The project's core package
- The contracts package
- The gateway package
- Checking the boundaries

## The targets of a service

| Target | Holds | Imports |
|---|---|---|
| `XCore` | Domain models, errors, repository protocols and commands, ports, use cases, workflows and activity containers, event handlers and the events' `Protobuf/` conversions | `Persistence`, `<Project>Authentication`, `Logging`, `Temporal` in a service with workflows; in a service with events `Events`, `SwiftProtobuf`, and its own or its producers' `XProtos`; and what else [Core may link](#what-core-may-link) |
| `XPostgres` | A scope per database role, repositories, prepared statements, row decoding, migrations | `XCore`, `PersistencePostgres`, `PostgresNIO`, `PostgresMigrations`, `AsyncAlgorithms`, `Logging`; `<Project>Authentication` where a table stores a `UserRole` |
| `XGRPC` | The service's proto services, `Protobuf/` conversions, gRPC clients for Core's ports | `XCore`, its own and its callees' `XProtos`, `GRPCCore`, `SwiftProtobuf`, `Authentication`, `OperationContext`, `<Project>Authentication`; `GRPCProtobuf` in a service with an idempotent create |
| `XValkey` | Repositories over Valkey | `XCore`, `Valkey` |
| `X<Provider>` | A third-party API behind a Core port (`LoansResend`); an adapter that names a broker's client the same way (`XKafka`), which events never need (the **events** skill's driver) | `XCore`, the provider's SDK; `NIOPosix` for work on `NIOThreadPool` |
| `X` | The executable: commands, configuration defaults and readers, applying the migrations, composition roots | Every target above, `<Project>Transport`, `<Project>Persistence`, drivers, transports, `Configuration`, `ServiceLifecycle`, `ArgumentParser`; `NIOSSL` with Valkey; `<Project>Events` and the events' driver, `EventsKafka` with `Kafka` or `EventsValkey`, in a service with events |

A service declares only the targets its plan needs: Catalog is `CatalogCore`, `CatalogPostgres`, `CatalogGRPC` and `Catalog`.

- Adapter targets never import each other. They meet in the executable, which hands one to another through Core's protocols: `GRPCCatalogClient` from XGRPC goes into `BorrowBookUseCase` and `LoanActivities`, which see only `any CatalogClient`.
- Generated contract types stay in XGRPC and the executable (descriptors for interceptors, `Client(wrapping:)`), and an event's message in XCore's `Events/` alone, so no use case names one; Postgres types stay in XPostgres and the executable; Temporal types in Core and the executable.
- Nothing outside the package links a service, so a service has one product, its executable, and its cross-target API is `package` (the **code-style** skill's access control).

## What Core may link

Core is the domain layer, holding the service's business rules. It links an external dependency when the project commits to it as a framework, as it commits to the standard library: `Logging` for every use case's log lines, `Events` for the events a use case publishes and a handler receives, with the contract their conversions name, and `Temporal` in a service with workflows, where `BorrowBook` starts its run with `TemporalClient` ([the body of a use case](use-cases.md#the-body-of-a-use-case)). What a use case only needs something from, such as the database, another service or a provider, stays behind a repository or a port that an adapter target implements.

## Package.swift template

Loans, the service with the most targets:

```swift
// swift-tools-version: 6.4

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .strictMemorySafety(),
]

let package = Package(
    name: "bookshelf-loans",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "loans", targets: ["Loans"])
    ],
    dependencies: [
        .package(url: "https://github.com/bookshelf/bookshelf-core.git", from: "1.0.0"),
        .package(url: "https://github.com/bookshelf/bookshelf-protos.git", from: "1.0.0"),
        .package(url: "https://github.com/apple/swift-configuration.git", from: "1.5.0", traits: []),
        .package(url: "https://github.com/apple/swift-temporal-sdk.git", from: "1.5.0"),
        // … one requirement per library a target imports, each from its latest release
    ],
    targets: [
        .target(
            name: "LoansCore",
            dependencies: [
                .product(name: "BookshelfAuthentication", package: "bookshelf-core"),
                .product(name: "Events", package: "swift-events"),
                .product(name: "LoansProtos", package: "bookshelf-protos"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Persistence", package: "swift-persistence"),
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
                .product(name: "Temporal", package: "swift-temporal-sdk"),
            ],
            swiftSettings: swiftSettings
        ),
        // … LoansPostgres, LoansGRPC and the executable the same way: each lists every target and product it imports,
        // product by product, with swiftSettings
    ],
    swiftLanguageModes: [.v6]
)
```

- The tools version is the newest Swift release: the toolchain the services build and deploy with, which the system libraries share. A public library's is instead the oldest Swift its users build with. 6.2 is the floor for these settings.
- `platforms: [.macOS(.v15)]` is the floor several dependencies declare; Linux ignores it. A dependency that requires a newer macOS raises it, with the reason in the package's README.
- Every target lists each target and product it imports. CI's `--explicit-target-dependency-import-check error` fails only an import the target can't reach (the **delivery** skill's gate), so listing a product reached through another dependency, such as `GRPCCore` through `LoansCore`, is kept by review.
- Each requirement follows [choosing versions](stack.md#choosing-versions).
- A target joins `Package.swift` when its first source file is written: SPM refuses a target with no sources, so a package builds target by target, Core first.
- A provider target (`LoansResend`) and test targets follow the same form, and the executable lists each. No target sets `.treatAllWarnings(as: .error)`: warnings fail CI's test builds (the **delivery** skill's gate), so a local or release build never stops on one.

## Swift settings

Every target in every package, services and libraries, builds in Swift 6 mode with the template's `swiftSettings`. Under `.strictMemorySafety()`, CI's warnings-as-errors fails an unsafe construct not marked `unsafe`; it doesn't flag `@unchecked Sendable`, which the boundary script checks. The code relies on `package` access, typed throws and package traits (the **code-style** skill). A server package never sets `.defaultIsolation(MainActor.self)`.

## Traits and Foundation

On Linux, full Foundation brings `FoundationInternationalization` and ICU's data into the binary; `FoundationEssentials` has the types a service uses without them. A target links full Foundation through owned code, a dependency's own imports, or a dependency's default traits. Owned code takes the conditional import (the **code-style** skill's Foundation); dependencies are declared here.

| Package | Traits that link full Foundation (`*` default) | Declare |
|---|---|---|
| hummingbird | `FullFoundation`* | `traits: ["ConfigurationSupport"]` where its configuration reader is used (the gateway), `traits: []` elsewhere |
| swift-openapi-runtime | `FullFoundation`* | `traits: []` |
| swift-configuration | `JSON`*, `YAML`, `PropertyList` | `traits: []`, plus `Reloading` or `CommandLineArguments` when used |
| swift-protobuf | `BinaryDelimitedStreams`* | `traits: []`, plus `FieldMaskUtilities` when a contract uses field masks |
| swift-otel | `OTLPHTTP`*, `OTLPGRPC`* | `traits: ["OTLPGRPC"]`: one exporter, over the gRPC stack every process links |

- Traits unify across the graph: a default trait is off only when every package that declares the dependency turns it off. `<project>-core`, `<project>-protos`, each service and the gateway turn off the same Foundation traits, and so must the libraries they depend on; the template's lower bounds are releases that do.
- A dependency that links full Foundation ([the stack](stack.md#full-foundation)) is recorded in the service's README, and owned code stays on `FoundationEssentials` (the **delivery** skill's Foundation linking).
- Before adding a dependency, list its traits with `swift package show-traits` and read its sources' Foundation imports. A library proves it in CI with the Foundation-linking check (the **delivery** skill's Foundation linking).

## Folder layout

```
bookshelf-loans/
├── Package.swift
└── Sources/
    ├── LoansCore/
    │   ├── Loans/
    │   │   ├── Loan.swift, LoanStatus.swift, LoanPolicy.swift, LoanEvent.swift, LoanEventKind.swift
    │   │   ├── Repository/         LoanRepository.swift, LoanRepositoryError.swift, LoanEventRepository.swift,
    │   │   │                       LoanEventRepositoryError.swift, Commands/CreateLoanCommand.swift
    │   │   └── UseCases/           BorrowBook/, ReturnBook/, ListLoans/, ListAllLoans/, MarkLoanOverdue/,
    │   │                           PublishLoanEvents/
    │   ├── Workflows/
    │   │   └── LoanWorkflow/       LoanWorkflow.swift, LoanActivities.swift, ActivityOptions+Loans.swift
    │   ├── Events/                 Event+LoanEvent.swift, Protobuf/LoanEvent+Protobuf.swift
    │   ├── Catalog/                Book.swift
    │   ├── Identity/               Member.swift
    │   ├── Paging/                 Page.swift, KeyedPage.swift
    │   └── Ports/                  CatalogClient.swift, CatalogClientError.swift, IdentityClient.swift, IdentityClientError.swift,
    │                               NoticeSender.swift
    ├── LoansPostgres/
    │   ├── Scopes/                 PostgresLoansScope.swift, PostgresLoansInternalScope.swift, PostgresLoansWorkerScope.swift
    │   ├── Repositories/Loans/     PostgresLoanRepository.swift
    │   ├── Statements/Loans/       CreateLoanStatement.swift, ActiveLoansByUserIDStatement.swift, LoansByUserIDStatement.swift,
    │   │                           CountLoansByUserIDStatement.swift, Loan+PostgresRow.swift
    │   ├── Extensions/             LoanStatus+PostgresCodable.swift
    │   └── Migrations/             LoansMigrations.swift, Role/GrantServiceRolePrivileges.swift, …, Loans/CreateLoansTable.swift, Loans/CreateLoansRLSPolicy.swift
    ├── LoansGRPC/
    │   ├── Loans/                  LoanService.swift, Protobuf/BorrowBookUseCaseInput+Protobuf.swift, Protobuf/Loan+Protobuf.swift
    │   └── Clients/                GRPCCatalogClient.swift, GRPCIdentityClient.swift, Protobuf/Book+Protobuf.swift
    ├── LoansResend/                ResendNoticeSender.swift
    └── Loans/
        ├── Loans.swift             the @main command
        ├── Configuration/          InMemoryProvider+ApplicationDefaults.swift, LoanPolicy+ConfigReader.swift
        ├── Database/               Migrations.swift
        ├── Serve/                  Serve.swift
        ├── Migrate/                Migrate.swift
        ├── BuildIndexes/           BuildIndexes.swift
        └── Worker/                 Worker.swift, Run.swift
```

Where each file goes, a type two areas share included: [folders](conventions.md#folders).

## The project's core package

```
bookshelf-core/
├── Package.swift
└── Sources/
    ├── BookshelfAuthentication/    UserIdentity.swift, UserRole.swift, OperationContext+User.swift, JWT+EdDSA.swift
    ├── BookshelfPersistence/       PostgresSettings+User.swift, UserSettingsInterceptor.swift,
    │                               PostgresClient.Configuration+ConfigReader.swift
    ├── BookshelfTransport/         TimedCertificateReloader.Configuration+ConfigReader.swift,
    │                               HTTP2ServerTransport.Posix.TransportSecurity+ConfigReader.swift,
    │                               HTTP2ClientTransport.Posix.TransportSecurity+ConfigReader.swift,
    │                               HTTP2ServerTransport.Posix.Config+ConfigReader.swift,
    │                               HTTP2ClientTransport.Posix.Config+ConfigReader.swift,
    │                               ServiceConfig+ConfigReader.swift, JWTAuthenticator+ConfigReader.swift
    ├── BookshelfEvents/            OutboxRelay.swift; on Kafka, KafkaProducerConfig+ConfigReader.swift,
    │                               KafkaConsumerConfig+ConfigReader.swift
    └── BookshelfTesting/           MockDatabase.swift, MockAuthenticator.swift
```

- One product per target, each its own dependency set: a Core target that links `BookshelfAuthentication` acquires no transport, driver or configuration product.
- `BookshelfAuthentication` depends on swift-authentication, swift-authentication-jwt and jwt-kit for the issuer's and authenticator's initializers (the **authentication** skill's signing keys), and swift-operation-context. `BookshelfPersistence` adds swift-persistence-postgres, postgres-nio, swift-nio-ssl for the TLS configuration, grpc-swift-2 for the interceptor, and swift-configuration; executables link it, and `XPostgresTests` for the settings it binds. `BookshelfTransport` adds grpc-swift-2 for `ServiceConfig`, grpc-swift-nio-transport, swift-nio-extras, swift-configuration, and swift-authentication-jwt for the authenticator's reader. `BookshelfEvents` depends on swift-service-lifecycle and swift-log, and on Kafka swift-kafka-client and swift-configuration for its readers; only the services with events (the **events** skill) link it, so no other service builds librdkafka.
- Its API is `public`, with `public import` for every product whose types it exposes.
- It releases with semantic versions; services depend on a release of it, never a branch or `.package(path:)`. A change to it, or to `<project>-protos`, is released and tagged first; each service and the gateway then raise their requirement. Before the shared packages have a remote, each is a local repository with its releases tagged, and a dependent names it by its `file://` URL and the same `from:`, which resolves as a release does; the URL becomes the remote's in one change once it exists.

## The contracts package

```
bookshelf-protos/
├── .github/CODEOWNERS                                each target's folder to its service's owners (the delivery skill)
├── Package.swift
└── Sources/
    ├── CatalogProtos/
    │   ├── CatalogProtos.swift                       empty: the generated files are the sources
    │   ├── bookshelf/catalog/v1/catalog.proto
    │   └── grpc-swift-proto-generator-config.json
    ├── IdentityProtos/                               the same files for bookshelf.identity.v1
    └── LoansProtos/                                  the same files for bookshelf.loans.v1, plus its events.proto
```

- Each target depends on `GRPCCore`, `GRPCProtobuf` and `SwiftProtobuf`, and runs grpc-swift-protobuf's `GRPCProtobufGenerator` plugin, whose `grpc-swift-proto-generator-config.json` generates clients, servers and messages, `public`, with access levels on imports.
- One library product per target; swift-protobuf declared with `traits: []`.
- The plugin generates at build time with the `protoc` swift-protobuf builds from source (`PROTOC_PATH` overrides it), so a build machine installs nothing, and generated files are never committed or edited.
- The package holds the `.proto` files and nothing else in Swift: conversions and validation belong to each service's `Protobuf/` folders.

## The gateway package

`bookshelf-gateway` has two targets, laid out as the **hummingbird** skill's package gives them: `GatewayHTTP`, the HTTP surface, and `Gateway`, the executable. `GatewayHTTP` links Hummingbird (`traits: ["ConfigurationSupport"]`), HummingbirdAuth, swift-openapi-runtime with the generator plugin, `Authentication`, `AuthenticationHummingbird`, `BookshelfAuthentication`, `GRPCCore`, `GRPCProtobuf` for the status details `ErrorMiddleware` reads, `SwiftProtobuf` for the well-known types' members (`Google_Protobuf_Timestamp.date`), `HTTPTypes` for the header names it reads, `Logging` for `ErrorMiddleware`'s log lines, and the `XProtos` of every upstream. It has no Core, Postgres or persistence target.

## Checking the boundaries

SPM checks that a target can reach what it imports, but not what a declaration should be. `scripts/check_boundaries.sh` checks the rest, printing the rule it checks above its violations and exiting non-zero if there is any, so it's run rather than read:

- `scripts/check_boundaries.sh <X> <Project>`, from a service's root (`check_boundaries.sh Loans Bookshelf`), the gateway's (`check_boundaries.sh Gateway Bookshelf`) or a modular monolith's, with the project as `<X>`, which checks every module (`check_boundaries.sh Bookshelf Bookshelf`): the hard rules in `SKILL.md`, ports, repositories and use case protocols, what a monolith's `XClients` holds, the conditional Foundation import, unstructured tasks and the main actor. It also lists each use of unchecked concurrency for review, without failing: every one is in an adapter target with its reason on the line above, as the **code-style** skill's concurrency allows.
- The style rules a script can see are the **code-style** skill's `scripts/check_style.sh`.
