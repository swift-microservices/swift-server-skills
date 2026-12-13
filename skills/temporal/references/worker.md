# The worker

How `worker run` runs every module's workflows, how both processes connect, and how a schedule is made.

## The worker

`<project> worker run` is one process, one task queue, and every module's workflows and activities:

```swift
var workerConfiguration = try TemporalWorker.Configuration(config: temporalConfig)
// Outlasts the longest activity timeout, so a deploy lets activities in flight finish.
workerConfiguration.gracefulShutdownPeriod = .seconds(35)
let temporalWorker = try TemporalWorker(
    configuration: workerConfiguration,
    target: temporalTarget,
    transportSecurity: temporalTransportSecurity,
    activityContainers: loanActivities,
    accountDeletionActivities,
    workflows: [
        LoanWorkflow.self,
        AccountDeletionWorkflow.self,
    ]
)
```

- Its databases connect as `<project>_service`. It holds no state, so it runs as many replicas as the work needs.
- The deployment's stop timeout is longer than the shutdown period.

## The connection

- `serve` builds one `TemporalClient`, which every use case that starts or reaches a run holds. Both processes read the same settings, under `temporal`: `host`, `port`, `namespace`, `taskQueue` and `tls`.
- The executable writes the readers, `init(config:)` in `Configuration/`, for `TemporalClient.Configuration`, `TemporalWorker.Configuration` and `ResolvableTargets.DNS`, so both processes share those keys. The two behind `tls`, for `TimedCertificateReloader.Configuration` and the mutual TLS itself, are the **security** skill's example.
- The namespace is the environment's. How the server admits a process is the plan's answer. With mutual TLS, the pair at `tls.certificatePath` and `tls.privateKeyPath` is reloaded from disk as it's renewed:

```swift
let temporalTLSConfig = temporalConfig.scoped(to: "tls")
let reloaderConfiguration = try TimedCertificateReloader.Configuration(config: temporalTLSConfig)
let temporalCertificateReloader = try TimedCertificateReloader.makeReloaderValidatingSources(configuration: reloaderConfiguration)
let temporalTarget = try ResolvableTargets.DNS(config: temporalConfig)
let temporalTransportSecurity = try HTTP2ClientTransport.Posix.TransportSecurity.mTLS(
    config: temporalTLSConfig,
    certificateReloader: temporalCertificateReloader
)
// serve only: the worker connects by itself.
let temporalClient = try TemporalClient(
    target: temporalTarget,
    transportSecurity: temporalTransportSecurity,
    configuration: try TemporalClient.Configuration(config: temporalConfig)
)
```

The reloader starts in the `ServiceGroup` before the client or the worker that presents its pair.

## Schedules

Recurring work is a workflow with a `static let scheduleId`. `worker run` creates the schedule before its `ServiceGroup` runs, over a client it opens for that step:

```swift
try await TemporalClient.connect(transport: temporalTransport, configuration: temporalClientConfiguration) { temporalClient in
    do {
        _ = try await temporalClient.createSchedule(
            id: IdentityCleanupWorkflow.scheduleId,
            workflowType: IdentityCleanupWorkflow.self,
            schedule: identityCleanupSchedule
        )
    } catch is ScheduleAlreadyRunningError {
        // Another replica or an earlier deploy created it.
    }
}
```

Rows that expire, such as sessions nobody came back for, are deleted this way.
