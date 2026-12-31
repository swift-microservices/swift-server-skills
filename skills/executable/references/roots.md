# Roots

Bookshelf's command and its three roots, in `Sources/Bookshelf/`.

## Contents
- The command
- Migrate
- Serve
- Worker

## The command

```swift
@main
struct Bookshelf: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "bookshelf",
        abstract: "Bookshelf's backend",
        subcommands: [
            Serve.self,
            Worker.self,
            Migrate.self,
        ],
        defaultSubcommand: Serve.self
    )
}
```

`Worker` is a group whose default subcommand is `Run`. Files: `Bookshelf.swift`, `Configuration/`, `Serve/Serve.swift`, `Worker/Worker.swift`, `Worker/Run.swift`, `Migrate/Migrate.swift`.

## Migrate

```swift
func run() async throws {
    // MARK: - Configuration
    …

    // MARK: - Logging
    …  // StreamLogHandler.standardOutput at logLevel, then the logger

    try await withLogger(logger) { logger in
        // MARK: - Infrastructure
        let postgresConfiguration = try PostgresClient.Configuration(config: config.scoped(to: "postgres.owner"))

        // MARK: - Composition
        let migrations = DatabaseMigrations()
        await migrations.add(contentsOf: UsersMigrations.all())
        await migrations.add(contentsOf: IdentityMigrations.all())
        await migrations.add(contentsOf: LoansMigrations.all())

        try await PostgresClient.withClient(configuration: postgresConfiguration) { client in
            try await migrations.apply(client: client, options: .ignoreUnknownMigrations, logger: logger, dryRun: false)
        }
        logger.info("Migrations applied")
    }
}
```

It's the only command that reads the owner's password.

`PostgresClient.withClient` is `<Project>Postgres`'s, for a command that runs once and for tests. Its client lives as long as the operation; `serve` and the worker run theirs in the `ServiceGroup`:

```swift
extension PostgresClient {
    package static func withClient<T: Sendable>(
        configuration: PostgresClient.Configuration,
        isolation: isolated (any Actor)? = #isolation,
        operation: (PostgresClient) async throws -> T
    ) async throws -> T {
        let client = PostgresClient(configuration: configuration, backgroundLogger: Logger.current)

        return try await withThrowingTaskGroup { group in
            group.addTask {
                await client.run()
            }
            defer { group.cancelAll() }

            return try await operation(client)
        }
    }
}
```

## Serve

```swift
try await withLogger(logger) { logger in
    // MARK: - Infrastructure
    // MARK: Keys
    let jwtConfig = config.scoped(to: "jwt")
    let authenticator = try await UserIdentityAuthenticator(config: jwtConfig)
    // The only process that signs tokens, so the only one that reads the private key.
    let accessTokenIssuer = try await JWTAccessTokenIssuer(config: jwtConfig)

    // MARK: Postgres
    let appPostgresConfiguration = try PostgresClient.Configuration(config: config.scoped(to: "postgres.app"))
    let appPostgresClient = PostgresClient(configuration: appPostgresConfiguration, backgroundLogger: logger)
    …  // identityPostgresClient, the same way

    // MARK: Temporal
    …  // temporalClient and temporalTaskQueue, as the temporal skill's worker reference builds them

    // MARK: - Composition
    // MARK: Users
    let usersDatabase = UserIdentityPostgresDatabase<PostgresUsersScope>(client: appPostgresClient)
    // Finding an account is for signing in, and for other use cases' rules; no route reaches it.
    let signInUsersDatabase = PostgresDatabase<PostgresUsersScope>(client: identityPostgresClient)
    let findUserByIDUseCase = FindUserByIDUseCase(database: signInUsersDatabase)

    // MARK: Catalog
    let catalogDatabase = UserIdentityPostgresDatabase<PostgresCatalogScope>(client: appPostgresClient)
    let getBookUseCase = GetBookUseCase(database: catalogDatabase)

    // MARK: Loans
    let loansDatabase = UserIdentityPostgresDatabase<PostgresLoansScope>(client: appPostgresClient)
    let loanPolicy = try LoanPolicy(config: config.scoped(to: "loans"))
    let loansController = LoansController(
        borrowBookUseCase: BorrowBookUseCase(
            database: loansDatabase,
            getBookUseCase: getBookUseCase,
            temporalClient: temporalClient,
            taskQueue: temporalTaskQueue,
            loanPolicy: loanPolicy
        ),
        listLoansUseCase: ListLoansUseCase(database: loansDatabase),
        listAllLoansUseCase: ListAllLoansUseCase(database: loansDatabase)
    )

    // MARK: - Router
    let router = Router(context: BasicRequestContext.self)
    router.addMiddleware {
        CORSMiddleware(…)
        TracingMiddleware()
        MetricsMiddleware()
        ErrorMiddleware()
        LogRequestsMiddleware(.info)
    }
    let api = API(
        authenticator: authenticator,
        healthController: HealthController(),
        loansController: loansController,
        …
    )
    api.addRoutes(to: router)

    // MARK: - Hummingbird
    let applicationConfiguration = ApplicationConfiguration(reader: config.scoped(to: "http.server"))
    let application = Application(router: router, configuration: applicationConfiguration, logger: logger)

    // MARK: - Lifecycle
    …
}
```

## Worker

```swift
// MARK: - Infrastructure
// MARK: Postgres
let servicePostgresConfiguration = try PostgresClient.Configuration(config: config.scoped(to: "postgres.service"))
let servicePostgresClient = PostgresClient(configuration: servicePostgresConfiguration, backgroundLogger: logger)

// MARK: - Composition
// MARK: Loans
let usersDatabase = PostgresDatabase<PostgresUsersScope>(client: servicePostgresClient)
let catalogDatabase = PostgresDatabase<PostgresCatalogScope>(client: servicePostgresClient)
let loansDatabase = PostgresDatabase<PostgresLoansScope>(client: servicePostgresClient)
let loanActivities = LoanActivities(
    database: loansDatabase,
    getBookUseCase: GetBookUseCase(database: catalogDatabase),
    findUserByIDUseCase: FindUserByIDUseCase(database: usersDatabase),
    emailSender: try ResendLoanEmailSender(client: resendClient, config: config.scoped(to: "email"))
)

// MARK: Workflows
let identityDatabase = PostgresDatabase<PostgresIdentityScope>(client: servicePostgresClient)
let accountDeletionActivities = AccountDeletionActivities(
    deleteCredentialsUseCase: DeleteCredentialsUseCase(database: identityDatabase),
    deleteUserLoansUseCase: DeleteUserLoansUseCase(database: loansDatabase),
    deleteUserUseCase: DeleteUserUseCase(database: usersDatabase),
    emailSender: …
)

// MARK: - Worker
…  // the TemporalWorker over both containers, as the temporal skill's worker reference gives it

// MARK: - Schedules
…
```

The worker reads no signing key and no HTTP settings.
