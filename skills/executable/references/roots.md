# Roots

The executable's command and the composition roots its subcommands run, section by section. The rules each shows are in `SKILL.md`.

## Contents
- The command
- A short-lived command
- Serve's root
- The worker's root
- A monolith's roots

## The command

`Loans.swift`, the `@main` command:

```swift
import ArgumentParser

@main
struct Loans: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "loans",
        abstract: "The Bookshelf loans service",
        subcommands: [
            Serve.self,
            Worker.self,
            Migrate.self,
            BuildIndexes.self,
        ],
        defaultSubcommand: Serve.self
    )
}
```

## A short-lived command

`Migrate/Migrate.swift`, a short-lived command:

```swift
struct Migrate: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "migrate",
        abstract: "Apply pending database migrations, then exit"
    )

    func run() async throws {
        // MARK: - Configuration
        …  // config, as in Serve

        // MARK: - Logging
        …  // LoggingSystem.bootstrap over StreamLogHandler at logLevel, then the logger

        // MARK: - Infrastructure
        let postgresConfig = config.scoped(to: "postgres")
        let ownerPostgresConfiguration = try PostgresClient.Configuration(config: postgresConfig, role: "owner")

        // MARK: - Composition
        try await PostgresClient.withClient(configuration: ownerPostgresConfiguration, logger: logger) { client in
            let migrations = Migrations(client: client, …, logger: logger)
            try await migrations.apply()
        }
    }
}
```

## Serve's root

`Serve/Serve.swift`, in sections marked in this order:

```swift
struct Serve: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "serve",
        abstract: "Serve the loans gRPC services"
    )

    func run() async throws {
        // MARK: - Configuration
        let config = ConfigReader(providers: [
            EnvironmentVariablesProvider(),
            InMemoryProvider.applicationDefaults,
        ])

        // MARK: - Observability
        var otelConfiguration = OTel.Configuration.default
        otelConfiguration.serviceName = "bookshelf-loans"
        let observability = try OTel.bootstrap(configuration: otelConfiguration)
        let logger = Logger(label: "bookshelf-loans")

        // MARK: - Infrastructure
        let tlsConfig = config.scoped(to: "tls")
        var certificateReloaderConfiguration = try TimedCertificateReloader.Configuration(config: tlsConfig)
        certificateReloaderConfiguration.logger = logger
        certificateReloaderConfiguration.onCertificateLoadFailed = { … }  // logs a warning
        let certificateReloader = try TimedCertificateReloader.makeReloaderValidatingSources(
            configuration: certificateReloaderConfiguration
        )
        let clientSecurity: HTTP2ClientTransport.Posix.TransportSecurity = try .mTLS(
            config: tlsConfig,
            certificateReloader: certificateReloader
        )

        let postgresConfig = config.scoped(to: "postgres")
        let servicePostgresConfiguration = try PostgresClient.Configuration(config: postgresConfig, role: "service")
        let postgresClient = PostgresClient(configuration: servicePostgresConfiguration, backgroundLogger: logger)
        …  // internalPostgresClient the same way, for the role "internal"

        let catalogConfig = config.scoped(to: "grpc.catalog")
        let catalogTransport = …  // HTTP2ClientTransport.Posix from catalogConfig's readers, over clientSecurity
        let catalogGRPCClient = …  // GRPCClient over catalogTransport, ClientOTelTracingInterceptor first

        let jwtConfig = config.scoped(to: "jwt")
        let authenticator = try await JWTAuthenticator<UserIdentity>(config: jwtConfig)

        let temporalConfig = config.scoped(to: "temporal")
        let temporalClientConfiguration = try TemporalClient.Configuration(configReader: temporalConfig)
        let temporalClient = …  // at temporal.host and temporal.port, secured as the plan's answer sets

        // MARK: - Composition
        // The caller's own loans run on the tenant database, where the policy confines each
        // transaction to the caller; administrators' reads, which bind no caller, run on the
        // internal one.
        let database = PostgresDatabase<PostgresLoansScope>(client: postgresClient, logger: logger)
        let internalDatabase = PostgresDatabase<PostgresLoansInternalScope>(
            client: internalPostgresClient,
            logger: logger
        )
        let catalogClient = GRPCCatalogClient(client: catalogGRPCClient)
        let taskQueue = try temporalConfig.requiredString(forKey: "worker.taskqueue")
        let loansConfig = config.scoped(to: "loans")
        let policy = try LoanPolicy(config: loansConfig)

        let borrowBookUseCase = BorrowBookUseCase(
            database: database,
            catalogClient: catalogClient,
            temporalClient: temporalClient,
            taskQueue: taskQueue,
            policy: policy,
            logger: logger
        )
        let listAllLoansUseCase = ListAllLoansUseCase(database: internalDatabase, logger: logger)
        …  // every other use case the same way, on its audience's database
        let loanService = …  // LoanService over every use case above, by name

        // MARK: - gRPC
        let serverConfig = config.scoped(to: "grpc.server")
        let serverTransport = …  // HTTP2ServerTransport.Posix from serverConfig's readers, mTLS over certificateReloader
        let serverHostname = try serverConfig.requiredString(forKey: "hostname")
        let serverTracing = ServerOTelTracingInterceptor(serverHostname: serverHostname, networkTransportMethod: "tcp")
        let bearerAuthentication = BearerAuthenticationInterceptor(authenticator: authenticator)
        let userSettings = UserSettingsInterceptor()
        let healthService = HealthService()
        healthService.provider.updateStatus(.serving, forService: "")
        let server = GRPCServer(
            transport: serverTransport,
            services: [loanService, healthService],
            interceptorPipeline: [
                .apply(serverTracing, to: .services([Bookshelf_Loans_V1_LoanService.descriptor])),
                .apply(bearerAuthentication, to: .services([Bookshelf_Loans_V1_LoanService.descriptor])),
                .apply(userSettings, to: .services([Bookshelf_Loans_V1_LoanService.descriptor])),
            ]
        )

        // MARK: - Lifecycle
        let serviceGroup = ServiceGroup(
            services: [
                observability,
                certificateReloader,
                postgresClient,
                internalPostgresClient,
                catalogGRPCClient,
                temporalClient,
                server,
            ],
            gracefulShutdownSignals: [.sigterm, .sigint],
            logger: logger
        )
        try await withLogger(logger) { _ in
            try await serviceGroup.run()
        }
    }
}
```

## The worker's root

`Worker/Run.swift` follows the same sections, with the worker's own infrastructure:

```swift
// MARK: - Infrastructure
…  // tls, temporal, and each upstream's transport and traced GRPCClient, built here as in Serve
let workerPostgresConfiguration = try PostgresClient.Configuration(config: postgresConfig, role: "worker")
let workerPostgresClient = PostgresClient(configuration: workerPostgresConfiguration, backgroundLogger: logger)

// MARK: - Composition
let workerDatabase = PostgresDatabase<PostgresLoansWorkerScope>(client: workerPostgresClient, logger: logger)
let markLoanOverdueUseCase = MarkLoanOverdueUseCase(database: workerDatabase, logger: logger)
let identityClient = GRPCIdentityClient(client: identityGRPCClient)
let catalogClient = GRPCCatalogClient(client: catalogGRPCClient)
let noticeSender = ResendNoticeSender(…)
let loanActivities = LoanActivities(
    markLoanOverdueUseCase: markLoanOverdueUseCase,
    identityClient: identityClient,
    catalogClient: catalogClient,
    noticeSender: noticeSender
)

// MARK: - Worker
var workerConfiguration = try TemporalWorker.Configuration(configReader: temporalConfig)
workerConfiguration.gracefulShutdownPeriod = try temporalConfig.requiredInt(
    forKey: "worker.gracefulShutdownPeriodSeconds",
    as: Duration.self
)
let worker = try TemporalWorker(
    configuration: workerConfiguration,
    target: .dns(host: temporalHost, port: temporalPort),
    transportSecurity: temporalSecurity,
    activityContainers: loanActivities,
    workflows: [LoanWorkflow.self]
)

// MARK: - Lifecycle
// observability, certificateReloader, workerPostgresClient, identityGRPCClient, catalogGRPCClient, worker
```

- The root builds each activity container from system use cases and port implementations, here XGRPC's and the provider target's, so no adapter target imports another, and registers the workflows. `activityContainers:` takes each container as its own argument.
- It sets `gracefulShutdownPeriod` as the **temporal** skill's worker requires, since the SDK's reader leaves it at zero.
- It applies the service's schedules before running its `ServiceGroup` (the **temporal** skill's recurring work).
- A service with events adds their section, and a service with events and no workflows builds no Temporal client or worker (the **events** skill's worker).
- The worker builds no server and no authenticator: it serves no RPCs, and the users it acts for are named in workflow inputs.

## A monolith's roots

A modular monolith's one executable (the **architecture** skill's monolith) has a service's commands, and each root runs every module: a service's sections in a service's order, with a mark per module inside Infrastructure and Composition. `Serve/Serve.swift` of `Bookshelf`, over in-process gRPC:

```swift
// MARK: - Infrastructure
let jwtConfig = config.scoped(to: "jwt")
let authenticator = try await JWTAuthenticator<UserIdentity>(config: jwtConfig)
…  // temporalTarget and temporalSecurity, once, from the root's temporal scope

// MARK: Catalog
let catalogConfig = config.scoped(to: "catalog")
let catalogPostgresConfig = catalogConfig.scoped(to: "postgres")
…  // catalogPostgresClient, as a service's root builds it

// MARK: Loans
let loansConfig = config.scoped(to: "loans")
…  // loansPostgresClient and loansInternalPostgresClient the same way
let loansTemporalConfig = loansConfig.scoped(to: "temporal")
let loansTemporalClientConfiguration = try TemporalClient.Configuration(configReader: loansTemporalConfig)
let loansTemporalClient = …  // at temporalTarget, over temporalSecurity

// MARK: In process
let serverHostname = try config.requiredString(forKey: "grpc.server.hostname")
let transport = InProcessTransport()
let clientTracing = ClientOTelTracingInterceptor(serverHostname: serverHostname, networkTransportMethod: "inproc")
let propagation = BearerPropagationInterceptor<UserIdentity>()
let grpcClient = GRPCClient(
    transport: transport.client,
    interceptorPipeline: [
        .apply(clientTracing, to: .all),
        .apply(
            propagation,
            to: .services([
                Bookshelf_Catalog_V1_BookService.descriptor,
                Bookshelf_Loans_V1_LoanService.descriptor,
            ])
        ),
    ]
)

// MARK: - Composition
// MARK: Catalog
…  // catalogDatabase, Catalog's use cases, bookService and bookInternalService

// MARK: Loans
let loansDatabase = PostgresDatabase<PostgresLoansScope>(client: loansPostgresClient, logger: logger)
let catalogClient = GRPCCatalogClient(client: grpcClient)
…  // Loans' use cases and loanService, as a service's root builds them

// MARK: - gRPC
…  // serverTracing, bearerAuthentication and userSettings, as a service's root builds them
let server = GRPCServer(
    transport: transport.server,
    services: [bookService, bookInternalService, loanService],
    interceptorPipeline: [
        …  // each interceptor on the descriptors a service's root applies it to
    ]
)

// MARK: - Router
let bookClient = Bookshelf_Catalog_V1_BookService.Client(wrapping: grpcClient)
let loanClient = Bookshelf_Loans_V1_LoanService.Client(wrapping: grpcClient)
…  // api, the router and its middleware, as the gateway's root builds them

// MARK: - Hummingbird
…

// MARK: - Lifecycle
// observability, the Temporal reloader, each module's database clients, each Temporal client,
// server, grpcClient, application
```

- A module's sections read its scope and build what its service's root would, under names that carry the module's (`loansPostgresClient`, `loansTemporalClient`). What the process has once comes before the first module: the authenticator, and the connection to Temporal, which every module's client and worker share.
- The in-process server comes before its client and the application last, so the application drains first, then the client, then the server.
- `grpc.server.hostname` names the process for the tracing interceptors, whose network transport is `inproc`; the server has no address.
- With direct calls there is no In process and no gRPC section: Composition builds each module's use cases, an owner before its callers, then its `XInternalService` from the ones on its internal database, each `XClients` adapter over its owner's `XInternalService`, then the controllers (the **hummingbird** skill's monolith).
- `Worker/Run.swift` builds each module's worker database and system use cases, the Events section (the **events** skill's in process), and a `TemporalWorker` per module with workflows, its relays and workers last in the one `ServiceGroup`. It adds an in-process server and client, with the tracing interceptors alone, only for the `XInternalService`s its activities and event handlers call.
- `Migrate/Migrate.swift` applies each module's migrations on a client of that module's owner, one module after another, and exits non-zero at the first failure.

