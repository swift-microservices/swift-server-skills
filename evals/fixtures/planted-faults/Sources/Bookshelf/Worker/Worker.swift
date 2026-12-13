import ArgumentParser
import Configuration
import GRPCNIOTransportHTTP2
import Loans
import Logging
import ServiceLifecycle
import Temporal
import UnixSignals

/// Runs every module's Temporal workflows and activities.
struct Worker: AsyncParsableCommand {
    static let configuration = CommandConfiguration(commandName: "worker", abstract: "Run the Temporal worker")

    func run() async throws {
        // MARK: - Configuration
        let config = ConfigReader(
            providers: [
                EnvironmentVariablesProvider(),
                InMemoryProvider(values: .defaults),
            ]
        )
        let logger = Logger(label: "bookshelf-worker")

        try await withLogger(logger) { _ in
            // MARK: - Worker
            let temporalConfig = config.scoped(to: "temporal")
            let host = try temporalConfig.requiredString(forKey: "host")
            let workerConfiguration = TemporalWorker.Configuration(
                namespace: try temporalConfig.requiredString(forKey: "namespace"),
                taskQueue: try temporalConfig.requiredString(forKey: "taskQueue"),
                instrumentation: TemporalWorker.Configuration.Instrumentation(serverHostname: host)
            )
            let temporalWorker = try TemporalWorker(
                configuration: workerConfiguration,
                target: .dns(host: host, port: 7233),
                transportSecurity: .tls,
                activityContainers: LoanActivities(emailSender: LoggingLoanEmailSender()),
                workflows: [LoanWorkflow.self]
            )

            // MARK: - Lifecycle
            let serviceGroup = ServiceGroup(
                services: [temporalWorker],
                gracefulShutdownSignals: [.sigterm, .sigint]
            )
            try await serviceGroup.run()
        }
    }
}
