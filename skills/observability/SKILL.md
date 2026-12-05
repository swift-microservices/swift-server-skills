---
name: observability
description: Makes Swift server processes observable. Use when setting up logging, a log level or label, what a log line may hold, metrics, distributed tracing across gRPC, HTTP and Temporal, OpenTelemetry export, or a health check for the platform's probes. Builds on swift-otel as the backend of swift-log, swift-metrics and swift-distributed-tracing, exporting over OTLP, and on grpc-swift-extras' health service. Not for app analytics or crash reporting. Applies even when the user only says logs, traces or health check.
---

# Observability

## Purpose

Decides what a process reports about itself: the backend its logs, metrics and traces leave through, what a log line may hold, how each hop continues its caller's trace, and the health its probes read. How a use case logs its outcomes is the **architecture** skill's; where that section sits in each root is the **executable** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' serve process, logging as `bookshelf-loans`, its worker as `bookshelf-loans-worker`, and the gateway's `GET /health`.

## The backend

swift-otel is the backend of swift-log, swift-metrics and swift-distributed-tracing in every long-running process, so its logs, metrics and traces leave together over OTLP.

- The root's Observability section, first after configuration, starts from `OTel.Configuration.default`, sets `serviceName` to the root's logger label, and calls `OTel.bootstrap(configuration:)` once. That call bootstraps all three systems and returns the one `Service` that exports them, which joins the `ServiceGroup` first. The root creates its `logger` after it. swift-otel's [examples](https://github.com/swift-otel/swift-otel/tree/main/Examples) show the same beside a server.
- swift-otel reads the OpenTelemetry environment variables itself, since the specification names them: the deployment sets `OTEL_EXPORTER_OTLP_ENDPOINT` and `OTEL_EXPORTER_OTLP_PROTOCOL=grpc`, and `OTEL_SWIFT_LOG_LEVEL` where the level isn't `info`.
- A short-lived command runs no `ServiceGroup` to export from: it bootstraps swift-log's `StreamLogHandler` at `logLevel`, which defaults to `info`, and its lines stay on the process's output, with no metrics or traces.

## Logging

- Each record carries its trace and span ids, so a line is found from its request's trace.
- The label is `<project>-<x>` for a serve process, `<project>-<x>-worker` for its worker and `<project>-gateway` for the gateway (`bookshelf-loans-worker`). A modular monolith's are `<project>` and `<project>-worker`.
- The root's `logger` is passed to every client, database, use case and server that takes one, and bound around the group's run with `withLogger(logger)` for the libraries that log through `Logger.current`, such as swift-temporal-sdk. Nothing creates a logger of its own.
- Metadata keys are lowerCamelCase: `loanID`, `userID`, `error`.
- Never logged: tokens, passwords, secrets and their digests, email addresses, names, request bodies.

## Metrics and tracing

- Each hop continues its caller's trace: `ClientOTelTracingInterceptor` first in every `GRPCClient`, `ServerOTelTracingInterceptor` first on every server, Hummingbird's `TracingMiddleware` and `MetricsMiddleware` on the gateway's router, and the SDK's tracing interceptors, which Temporal's configuration readers install and a root never replaces. An event carries no trace: the relay and each consumer start their own spans.
- A service's request rate, errors and duration come from the spans its tracing interceptors export.
- The interceptors keep `includeRequestMetadata` and `includeResponseMetadata` off, since request metadata holds the bearer token, and the deployment's probes record no spans.

## Health

Each serve process reports its health over gRPC, and the gateway over HTTP, so the deployment sends traffic only to a process that's up:

- Serve registers grpc-swift-extras' `HealthService` (`grpc.health.v1`) beside its services and marks the server serving as it builds it (the **executable** skill's composition root). No interceptor applies to its descriptor, so a probe needs no token.
- The gateway answers `GET /health` with `200 OK`, outside `/v1` and every tier, on a route registered before the router's middleware, which applies only to the routes added after it (the **hummingbird** skill's gateway's root).
- Health reports the process, never its dependencies: a status that followed Postgres or an upstream would mark every replica unhealthy when one dependency fails, and the platform would restart them all at once.
- A modular monolith's serve answers `GET /health` as the gateway does, and nothing probes its in-process gRPC server.
- The worker serves nothing and has no health check; Temporal shows whether it polls, and the events' driver whether a consumer keeps up (the **events** skill's transport).

## Troubleshooting

- A `LoggingSystem.bootstrap` left in a long-running root beside `OTel.bootstrap(configuration:)` bootstraps logging a second time, which stops the process as it starts ([the backend](#the-backend)).
- A `Logger` created before `OTel.bootstrap(configuration:)` keeps swift-log's default handler, so its lines stay on the process's output and never reach the collector ([the backend](#the-backend)).
- A tracing interceptor with `includeRequestMetadata` on records the caller's bearer token in every span it exports ([metrics and tracing](#metrics-and-tracing)).
- Middleware added to the gateway's router before `/health` traces, measures and logs every probe ([health](#health)).

## Prerequisites

- The **executable** skill, whose composition roots bootstrap the backend, and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify builds and tests what this skill's code must pass.

## Limitations

- The collector that receives OTLP, what stores and shows its data, dashboards and alerts are outside this skill, as the **architecture** skill's out of scope lists.

## References

Read a reference only when the task reaches its row.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **executable** skill's Add the executable runs Instrument a process, and the **delivery** skill's Prepare for production names this skill.

| Checklist | When |
|---|---|
| [Instrument a process](references/checklists.md#instrument-a-process) | A long-running root's logs, metrics, traces and health |
