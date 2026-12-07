# Roots

The executable's command and the composition roots its subcommands run, section by section. The rules each shows are in `SKILL.md`.

## Contents
- The command
- A short-lived command
- Serve's root
- The worker's root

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

        try await withLogger(logger) { _ in
            // MARK: - Infrastructure
            let postgresConfig = config.scoped(to: "postgres")
            let ownerPostgresConfiguration = try PostgresClient.Configuration(config: postgresConfig, role: "owner")

            // MARK: - Composition
            try await PostgresClient.withClient(configuration: ownerPostgresConfiguration, logger: logger) { client in
                let migrations = Migrations(client: client, …)
                try await migrations.apply()
            }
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
        otelConfiguration.traces.otlpExporter.protocol = .grpc
        otelConfiguration.metrics.otlpExporter.protocol = .grpc
        otelConfiguration.logs.otlpExporter.protocol = .grpc
        let observability = try OTel.bootstrap(configuration: otelConfiguration)
        let logger = Logger(label: "bookshelf-loans")

        try await withLogger(logger) { _ in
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
            let catalogTransport = …  // HTTP2ClientTransport.Posix at catalogConfig's host and port, over clientSecurity, balancing .roundRobin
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
                policy: policy
            )
            let listAllLoansUseCase = ListAllLoansUseCase(database: internalDatabase)
            …  // every other use case the same way, on its audience's database
            let loanService = …  // LoanService over every use case above, by name

            // MARK: - gRPC
            let serverConfig = config.scoped(to: "grpc.server")
            let serverTransport = …  // HTTP2ServerTransport.Posix at serverConfig's host and port, mTLS over certificateReloader
            let serverHostname = try serverConfig.requiredString(forKey: "hostname")
            let serverTracing = ServerOTelTracingInterceptor(serverHostname: serverHostname, networkTransportMethod: "tcp")
            let bearerAuthentication = BearerAuthenticationInterceptor(authenticator: authenticator)
            let userSettings = UserSettingsInterceptor()
            let server = GRPCServer(
                transport: serverTransport,
                services: [loanService],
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
let markLoanOverdueUseCase = MarkLoanOverdueUseCase(database: workerDatabase)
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

- The root builds each activity container from system use cases and port implementations, here XGRPC's and the provider target's, and registers the workflows.
- It sets `gracefulShutdownPeriod` as the **temporal** skill's worker requires.
- It applies the service's schedules before running its `ServiceGroup` (the **temporal** skill's recurring work).
- A service with events adds their section, and builds the Temporal worker when it has workflows (the **events** skill's worker).
- The worker's Infrastructure builds the certificate reloaders and the clients its worker, relay, consumers and activities use.
