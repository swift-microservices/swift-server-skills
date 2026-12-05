# Transport

How each process reaches Temporal: the client that serve's use cases and the worker hold, the worker, how both connect as the plan answers, namespaces and task queues, the keys the SDK's readers require, and both in the `ServiceGroup`. Where the client and the worker are built is the **executable** skill's composition roots.

## Contents
- The client
- The worker
- Connecting
- Namespaces and task queues
- The readers' keys
- Lifecycle

## The client

- `TemporalClient` is concrete: the use cases that start or reach runs hold it as it is, with the task queue as a `String` ([starting a run](workflows.md#starting-a-run-from-a-use-case)), and their tests run on `TemporalTestKit`'s test server (the **testing** skill's test targets).
- The serve process builds one client, from `TemporalClient.Configuration(configReader:)` over the `temporal` scope, and passes it to every use case that needs it.
- Only an executable builds a client or a worker (the **architecture** skill's hard rules).

## The worker

`x worker run` builds the worker in its own root (the **executable** skill's worker's root):
- It registers every workflow of the service, and every activity of their containers: `LoanActivities(…).allActivities`.
- It connects to Postgres as the worker role (the **persistence** skill's database roles).
- The SDK's reader leaves `gracefulShutdownPeriod` at zero, which cancels in-flight activities at every deploy and retries them, repeating their effects. The root sets it from `temporal.worker.gracefulShutdownPeriodSeconds`, defaulting to the longest activity's `startToCloseTimeout` (30), and the deployment's stop timeout exceeds it.

## Connecting

How each process connects to Temporal, such as Temporal Cloud with an API key over TLS, or a self-hosted server with mTLS, is a question the plan puts to the user, with no default; the roots build the connection the answer names. Whatever the answer, each process reaches its own namespace only, and a setup that would let it reach another's goes to the user as a question too.

With mTLS, the process presents a pair of its own under `temporal.tls`, reloaded like the process's gRPC pair (the **security** skill's mutual TLS):

```swift
let temporalTLSConfig = temporalConfig.scoped(to: "tls")
let temporalReloaderConfiguration = try TimedCertificateReloader.Configuration(config: temporalTLSConfig)
let temporalReloader = try TimedCertificateReloader.makeReloaderValidatingSources(
    configuration: temporalReloaderConfiguration
)
let temporalSecurity = try HTTP2ClientTransport.Posix.TransportSecurity.mTLS(
    config: temporalTLSConfig,
    certificateReloader: temporalReloader
)
let temporalTarget = …  // .dns(host:port:), from temporal.host and temporal.port
let temporalClient = try TemporalClient(
    target: temporalTarget,
    transportSecurity: temporalSecurity,
    configuration: temporalClientConfiguration
)
```

- The worker connects with its own `TemporalWorker(configuration:target:transportSecurity:…)` the same way, and the reloader runs in the `ServiceGroup` beside it.
- Whether Temporal shares the process's pair or has its own is the project's choice, recorded once; a server several environments share calls for a pair of its own.

## Namespaces and task queues

- Each service has its own namespace, named like its package (`bookshelf-loans`), so its runs, schedules and retention are its own. No service reaches another's runs: what another service must do, it asks through that service's contract.
- Each service has one task queue, named for it (`loans`), under the SDK's key `temporal.worker.taskqueue`, which the serve process also reads for its starts.
- A modular monolith has one namespace, named like its package (`bookshelf`), and a task queue per module with workflows (`loans`). The process connects once, under the root's `temporal` scope, where `serve` builds its one `TemporalClient`, which each module's use cases hold with their own module's task queue. `worker run` builds a `TemporalWorker` per such module, from the worker's keys under the module's scope (`loans.temporal.worker.taskqueue`), in the root's one `ServiceGroup` (the **executable** skill's monolith's roots). Its workers stop one after another, so the deployment's stop timeout exceeds the sum of their shutdown periods. A module reaches only its own runs, as a service does, and one that becomes a service keeps the namespace and its task queue, so its runs continue.

## The readers' keys

swift-temporal-sdk's readers, `TemporalClient.Configuration(configReader:)` and `TemporalWorker.Configuration(configReader:)`, require their keys before a root runs, so the defaults or the deployment set every one (the **configuration** skill):

| Key | Value | Set by |
|---|---|---|
| `temporal.client.namespace`, `temporal.worker.namespace` | The service's namespace, the same in both | The defaults |
| `temporal.worker.taskqueue` | The service's task queue | The defaults |
| `temporal.client.instrumentation.serverhostname`, `temporal.worker.client.instrumentation.serverhostname` | The Temporal host | The deployment |
| `temporal.worker.buildid` | The image's commit | The deployment |
| `temporal.worker.client.identity` | The process's identity | The deployment |

A release of the SDK may require another key, which reading its readers' source finds (the **configuration** skill's readers).

## Lifecycle

- `TemporalClient` and `TemporalWorker` are each a `Service`: each runs in its root's one `ServiceGroup`, after the certificate reloaders and database clients it depends on (the **executable** skill's ServiceGroup).
- The worker applies the service's schedules before its group runs ([recurring work](workflows.md#recurring-work)).
