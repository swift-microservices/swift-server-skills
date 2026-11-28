# Test targets

What each test target proves, and over what: a service's, then `<project>-core`'s. Which modules have one, and what a test target may depend on, are in `SKILL.md`.

## A service's test targets

Loans' `LoansCoreTests`:

```swift
.testTarget(
    name: "LoansCoreTests",
    dependencies: [
        "LoansCore",
        .product(name: "BookshelfAuthentication", package: "bookshelf-core"),
        .product(name: "BookshelfTesting", package: "bookshelf-core"),
        .product(name: "Logging", package: "swift-log"),
        .product(name: "Temporal", package: "swift-temporal-sdk"),
        .product(name: "TemporalTestKit", package: "swift-temporal-sdk"),
    ],
    swiftSettings: swiftSettings
),
```

| Test target | Tests | Over |
|---|---|---|
| `XCoreTests` | Each use case: its result and every case of its error | `MockDatabase` with a scope of mock repositories, and mocks of its ports; `TemporalTestKit`'s test server for one that starts a workflow, since `TemporalClient` is a concrete type |
| `XCoreTests`, for workflows | Each workflow's path | `TemporalTestKit`'s time-skipping test server, running the activity container over mocks |
| `XCoreTests`, for workflow changes | Each workflow replays the histories recorded from its runs | `WorkflowReplayer` over the histories in `Histories/<WorkflowName>/`, recorded from runs of the workflow's previous release |
| `XCoreTests`, for activity containers | Each activity's mapping, calling its method directly | Mocks of the container's use case and port protocols |
| `XGRPCTests` | Each handler: the caller it requires, its conversions, every error case's status; each client for a port: its request, its conversion, the statuses it translates | Mock use cases, and a principal bound in `OperationContext`; a stub of the other service's contract over `GRPCInProcessTransport` |
| `XPostgresTests` | Statements, repositories, row-level security as each role, migrations | A real Postgres, which no mock can stand in for |
| `XValkeyTests` | Each repository's commands, expiries and atomic reads | A real Valkey, since `ValkeyClientProtocol` can't be mocked by hand |
| `XKafkaTests` | Each event handler, calling `receive(_:)` directly: the kinds it ignores, its conversion's rejections, every case's outcome; each publisher's conversion | Mock use cases, and events the test builds; no broker, since the producer is concrete and a handler never sees it |
| `GatewayHTTPTests` | Routes in their tiers, conversions, problem details | Mock upstream clients and `MockAuthenticator` |

- A workflow's suite takes the trait `.temporalTimeSkippingTestServer`, and a starting use case's `.temporalTestServer`; how a test connects a client or runs a worker on it is `TemporalTestKit`'s documentation.
- `XPostgresTests` share one harness, in `Support/TestDatabase.swift`, that applies `XMigrations.all(…)`, the list the executable applies, and gives each test a `PostgresDatabase` per role, so a test of row-level security runs the statements the service runs, as the role that runs them.
- `X<Provider>Tests` test the provider target's mapping the same way, and the executable's readers and defaults, when tested, are in `XTests`.

## The core package's test targets

`<project>-core`'s products are what every service trusts, so their tests prove:

| Test target | Proves |
|---|---|
| `<Project>AuthenticationTests` | The token's exact claims; the issue-and-verify round trip through `JWTIssuer(privateKey:)` and `JWTAuthenticator(publicKeys:)`, with the key's `kid` in the header; refusal of an expired token, of a `sub` that isn't a UUID and of a key the authenticator doesn't hold; the `.user` metadata provider |
| `<Project>PersistenceTests` | Both branches of `UserSettingsInterceptor`: a bound user's setting, and nothing when none is bound |
| `<Project>TransportTests` | `InternalCallerInterceptor` admits a listed RPC's caller by a DNS name in any case, refuses another caller, a certificate that names the caller only as its common name, and a call with no certificate, and passes an RPC it doesn't list |
| `<Project>EventsTests` | `EventConsumer` stores an offset only once its handler returns or rejects, retries any other error, and skips a value that doesn't decode; the readers' settings. |

`<Project>Testing` has no test target: the tests that use it prove the mocks, and every service's startup proves `<Project>Transport`'s readers.
