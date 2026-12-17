# The worker

How `worker run` runs every module's workflows, how both processes connect, and how a schedule is made.

## The worker

`<project> worker run` is one process, one task queue, and every module's workflows and activities:

```swift
var workerConfiguration = try TemporalWorker.Configuration(configReader: temporalConfig)
// Outlasts the longest activity timeout, so a deploy lets activities in flight finish.
workerConfiguration.gracefulShutdownPeriod = try temporalConfig.requiredInt(
    forKey: "worker.gracefulShutdownPeriodSeconds",
    as: Duration.self
)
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

- `serve` builds one `TemporalClient`, which every use case that starts or reaches a run holds. `worker run` opens one for its [schedules](#schedules).
- The SDK reads the client's and the worker's settings itself, with `init(configReader:)`. The executable writes an `init(config:)` for `ResolvableTargets.DNS`, which has no reader. The two behind `tls`, for `TimedCertificateReloader.Configuration` and the mutual TLS itself, are the **security** skill's example.

| Keys, under `temporal` | Read by | Value |
|---|---|---|
| `host`, `port` | Both processes, for the target | The environment's; `port` has a default |
| `client.namespace`, `client.instrumentation.serverhostname` | Both processes, for the client | The environment's: its namespace, and the same name as `host` |
| `worker.namespace`, `worker.client.instrumentation.serverhostname` | The worker | The same two values |
| `worker.taskqueue` | The worker, and `serve` to start runs | A default, `bookshelf` |
| `worker.buildid`, `worker.client.identity`, `worker.gracefulShutdownPeriodSeconds` | The worker | Defaults |
| `worker.heartbeatintervalms` | The worker | A default, `60_000`, which lists it on the Temporal UI's Workers page |
| `tls.…` | Both processes | Defaults, the mounted files' paths |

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
    configuration: try TemporalClient.Configuration(configReader: temporalConfig)
)
let temporalTaskQueue = try temporalConfig.requiredString(forKey: "worker.taskqueue")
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
