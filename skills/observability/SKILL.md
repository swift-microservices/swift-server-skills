---
name: observability
description: Makes Swift server processes observable. Use when setting up logging, a log level or label, what a log line may hold, metrics, distributed tracing across gRPC, HTTP and Temporal, OpenTelemetry export, or a health check for the platform's probes. Builds on swift-log, swift-otel and grpc-swift-extras' health service, with logs, metrics and traces exported over OTLP. Not for app analytics or crash reporting. Applies even when the user only says logs, traces or health check.
---

# Observability

## Purpose

Decides what a process reports about itself: its logging system and what a log line may hold, its metrics and traces and how each hop continues its caller's trace, and the health its probes read. How a use case logs its outcomes is the **architecture** skill's; the section of each root that bootstraps these is the **executable** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' serve process, logging as `bookshelf-loans`, its worker as `bookshelf-loans-worker`, and the gateway's `GET /health`.

## Logging

- Logs leave a long-running process over OTLP, beside its metrics and traces. Its Logging section, first after configuration, builds swift-otel's logging backend with `OTel.makeLoggingBackend(configuration:)` and bootstraps `LoggingSystem` once over the backend's handler, which stamps each record with its trace and span ids.
- That handler takes no metadata provider, so the factory wraps it in a `MultiplexLogHandler` holding `.user` from `<Project>Authentication` (the **authentication** skill's verifying and binding the caller), which adds the caller's `userID` to every line of a request.
- A short-lived command runs no `ServiceGroup` to export from: it bootstraps swift-log's `StreamLogHandler`, and its lines stay on the process's output.
- The level comes from `logLevel`, defaulting to `info`. The label is `<project>-<x>` for a serve process, `<project>-<x>-worker` for its worker and `<project>-gateway` for the gateway (`bookshelf-loans-worker`).
- The root's `logger` is passed to every client, database, use case and server that takes one, and bound around the group's run with `withLogger(logger)` for the libraries that log through `Logger.current`, such as swift-temporal-sdk. Nothing creates a logger of its own.
- Metadata keys are lowerCamelCase: `loanID`, `userID`, `error`.
- Never logged: tokens, passwords, secrets and their digests, email addresses, names, request bodies.

## Metrics and tracing

- Every long-running root bootstraps swift-otel's metrics and tracing in its Observability section, after Logging: `OTel.bootstrap(configuration:)` over the configuration Logging built, with `logs.enabled` off since Logging has bootstrapped them, sets both systems once and returns the exporters' `Service`. The logging backend's `Service`, then this one, join the `ServiceGroup` first. The service name is the root's logger label. A short-lived command bootstraps neither.
- swift-otel reads the OpenTelemetry environment variables itself, since the specification names them: the deployment sets `OTEL_EXPORTER_OTLP_ENDPOINT` and `OTEL_EXPORTER_OTLP_PROTOCOL=grpc`.
- Each hop continues its caller's trace: `ClientOTelTracingInterceptor` first in every `GRPCClient`, `ServerOTelTracingInterceptor` after `InternalCallerInterceptor` on every server, Hummingbird's `TracingMiddleware` and `MetricsMiddleware` on the gateway's router, and the SDK's tracing interceptors, which Temporal's configuration readers install and a root never replaces. An event carries no trace: the relay and each consumer start their own spans.
- A service's request rate, errors and duration come from the spans its tracing interceptors export; no interceptor or use case records a metric of its own.
- The interceptors keep `includeRequestMetadata` and `includeResponseMetadata` off, since request metadata holds the bearer token, and the deployment's probes record no spans.

## Health

Each serve process reports its health over gRPC, and the gateway over HTTP, so the deployment sends traffic only to a process that's up:

- Serve registers grpc-swift-extras' `HealthService` (`grpc.health.v1`) beside its services and marks the server serving as it builds it (the **executable** skill's composition root). No interceptor but `InternalCallerInterceptor`, which passes it, applies to its descriptor, so a probe needs no token.
- The gateway answers `GET /health` with `200 OK`, outside `/v1` and every tier, on a route registered before the router's middleware, which applies only to the routes added after it (the **hummingbird** skill's gateway's root).
- Health reports the process, never its dependencies: a status that followed Postgres or an upstream would mark every replica unhealthy when one dependency fails, and the platform would restart them all at once.
- The worker serves nothing and has no health check; Temporal shows whether it polls, and a consumer's lag whether it consumes (the **events** skill's worker).

## Troubleshooting

- `OTel.bootstrap(configuration:)` with `logs.enabled` left on bootstraps `LoggingSystem` a second time, which stops the process as it starts ([metrics and tracing](#metrics-and-tracing)).
- A tracing interceptor with `includeRequestMetadata` on records the caller's bearer token in every span it exports ([metrics and tracing](#metrics-and-tracing)).
- Middleware added to the gateway's router before `/health` traces, measures and logs every probe ([health](#health)).

## Prerequisites

- The **executable** skill, whose composition roots bootstrap logging and observability, and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify builds and tests what this skill's code must pass.

## Limitations

- Observability backends, dashboards and alerts are outside this skill, as the **architecture** skill's out of scope lists.

## Instructions

Copy the checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. The **architecture** skill's Add a service and the **delivery** skill's Prepare for production name it.

### Instrument a process

A long-running root's logging, tracing and health.

```
- [ ] Bootstrap logging first after configuration, over swift-otel's logging backend with the .user metadata provider, at logLevel (Logging)
- [ ] Bootstrap swift-otel's metrics and tracing in the Observability section, logs off there, both services first in the ServiceGroup (Metrics and tracing)
- [ ] Put the tracing interceptors and middleware at every hop, with request and response metadata off (Metrics and tracing)
- [ ] Register grpc.health.v1 in Serve, or GET /health first on the gateway's router (Health)
- [ ] Check each log line holds nothing the never-logged list names (Logging)
- [ ] The delivery skill's Verify
```
