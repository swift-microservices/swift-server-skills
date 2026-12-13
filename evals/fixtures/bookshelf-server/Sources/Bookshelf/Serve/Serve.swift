import ArgumentParser
import AuthenticationJWT
import BookshelfJWT
import BookshelfPostgres
import Configuration
import Gateway
import Hummingbird
import Loans
import LoansPostgres
import Logging
import PersistencePostgres
import PostgresNIO
import ServiceLifecycle
import UnixSignals

/// Serves the HTTP API over every module's use cases, as `bookshelf_app`.
struct Serve: AsyncParsableCommand {
    static let configuration = CommandConfiguration(commandName: "serve", abstract: "Serve the HTTP API")

    func run() async throws {
        // MARK: - Configuration
        let config = ConfigReader(
            providers: [
                EnvironmentVariablesProvider(),
                InMemoryProvider(values: .defaults),
            ]
        )
        let logger = Logger(label: "bookshelf-server")

        try await withLogger(logger) { logger in
            // MARK: - Infrastructure
            let jwtAuthenticator = try await JWTAuthenticator<JWTUserIdentity>(config: config.scoped(to: "jwt"))
            let authenticator = UserIdentityAuthenticator(authenticator: jwtAuthenticator)
            let appPostgresConfiguration = try PostgresClient.Configuration(config: config.scoped(to: "postgres.app"))
            let appPostgresClient = PostgresClient(configuration: appPostgresConfiguration, backgroundLogger: logger)

            // MARK: - Composition
            // MARK: Loans
            let loansDatabase = UserIdentityPostgresDatabase<PostgresLoansScope>(client: appPostgresClient)
            let loansController = LoansController(
                returnBookUseCase: ReturnBookUseCase(database: loansDatabase)
            )

            // MARK: - Router
            let router = Router(context: BasicRequestContext.self)
            let api = API(authenticator: authenticator, loansController: loansController)
            api.addRoutes(to: router)
            let application = Application(
                router: router,
                configuration: ApplicationConfiguration(reader: config.scoped(to: "http.server")),
                logger: logger
            )

            // MARK: - Lifecycle
            let serviceGroup = ServiceGroup(
                services: [
                    appPostgresClient,
                    application,
                ],
                gracefulShutdownSignals: [.sigterm, .sigint]
            )
            try await serviceGroup.run()
        }
    }
}
