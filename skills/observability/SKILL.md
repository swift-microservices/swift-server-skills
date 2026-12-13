---
name: observability
description: Makes Swift server processes observable. Use when setting up logging, a log level or label, deciding what a log line may hold, metrics, distributed tracing across HTTP and Temporal, OpenTelemetry export, or a health check. Builds on swift-otel as the backend of swift-log, swift-metrics and swift-distributed-tracing, exporting over OTLP. Not for app analytics or crash reporting. Applies even when the user only says logs, traces or health check.
---

# Observability

`serve` and the worker send logs, metrics and traces to an OpenTelemetry collector, and print their logs to standard output too.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift, and the **executable** skill when a root changes.
- After the conversation is compacted, load this skill again.

## The backend

Each long-running root's Observability section, right after its configuration:

```swift
var otelConfiguration = OTel.Configuration.default
otelConfiguration.serviceName = "bookshelf-server"

// Logs go to standard output too, where they can be read when the collector is down.
let otelLogging = try OTel.makeLoggingBackend(configuration: otelConfiguration)
LoggingSystem.bootstrap { label in
    MultiplexLogHandler([
        otelLogging.factory(label),
        StreamLogHandler.standardOutput(label: label),
    ])
}

// Logs already have their backend, so `bootstrap` sets up metrics and traces alone.
otelConfiguration.logs.enabled = false
let otelMetricsAndTraces = try OTel.bootstrap(configuration: otelConfiguration)
let logger = Logger(label: "bookshelf-server")
```

- `otelLogging.service`, `otelMetricsAndTraces` and a `SystemMetricsMonitor` open the `ServiceGroup`.
- The label and the service name are `<project>-server` and `<project>-worker`.
- The `OTEL_` variables configure the export: `OTEL_EXPORTER_OTLP_ENDPOINT`, and `OTEL_RESOURCE_ATTRIBUTES` with `deployment.environment.name`.
- `migrate` and other one-off commands log to standard output alone, at `logLevel`.

## Logging

- The root runs everything inside `withLogger(logger)`, and the code below logs through `Logger.current`. A library call that takes a logger gets `Logger.current`.
- A boundary adds what its work is about once, with `withLogger(mergingMetadata:)`, as the gateway adds `userId`.
- A message is a short sentence of what happened: `Book borrowed`. A metadata key is the value's name in code: `loanId`, `workflowId`.
- People are named by user id. A line holds no address, name, token, password, digest or request body.

| Level | For |
|---|---|
| `info` | What happened: a change that committed, a workflow's step |
| `warning` | What needs a look: a refresh token used twice, a webhook that doesn't verify, someone else on an administrator's use case |
| `error` | An unexpected failure, logged once, where the request or the activity ends |

## Metrics and tracing

- Hummingbird's `TracingMiddleware` and `MetricsMiddleware` cover every route.
- swift-temporal-sdk's client and worker continue the trace, so one trace follows a request into the workflow it starts and every attempt of its activities. Their configurations carry `Instrumentation(serverHostname:)`.
- A log line carries its trace's id.

## Health

`GET /health`, outside `/v1`, answers `200` while the process is up. It asks nothing of Postgres or Temporal, so their outage leaves a working server running.

## Examples

```swift
Logger.current.info("Book borrowed", metadata: ["loanId": "\(loan.id.uuidString.lowercased())"])
```

## Checklists

### Instrument a process

```
- [ ] The Observability section, first after configuration, and its services first in the ServiceGroup (The backend)
- [ ] Everything after it inside withLogger(logger) (Logging)
- [ ] The tracing and metrics middleware, and Temporal's instrumentation (Metrics and tracing)
- [ ] GET /health in serve (Health)
- [ ] Each log line names people by id and holds no secret (Logging)
- [ ] The delivery skill's Verify
```

## Gotchas

- Bootstrapping logging twice stops the process as it starts: `logs.enabled = false` keeps `OTel.bootstrap` from doing it again.
- A `Logger` made before `LoggingSystem.bootstrap` keeps the default handler, so its lines never reach the collector.
