---
name: testing
description: Tests Swift server packages. Use when adding or fixing tests, a test target, a mock for a repository, port or use case, tests against a real Postgres or Valkey, a workflow's tests on Temporal's test server, or reviewing a package's tests. Builds on Swift Testing, with a test target per module. Not for UI tests of apps. Applies even when the user only says tests or coverage.
---

# Testing

## Purpose

Decides how a Swift server package is tested: its test targets, what each proves and over what, and its mocks. Tests follow the module map. The **code-style** skill governs `Sources/`; the test code in `Tests/` uses Swift Testing: `@Test`, `#expect`, traits and parameterized cases.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `LoansCoreTests` and `LoansGRPCTests` for a service, and `bookshelf-core`'s test targets for what every service trusts.

## Test targets

Each module has a test target, except `<Project>Testing`, `<project>-protos`' targets and an executable with no readers worth testing. It depends on the module, the modules whose types its tests name (`XCore` for an adapter's), and the mocks it needs, never another adapter or the executable:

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

- A test runs only its module's code, over mocks of the rest: a handler's test doesn't build a use case, and a use case's test never reaches Postgres.
- A workflow's suite takes the trait `.temporalTimeSkippingTestServer`, and a starting use case's `.temporalTestServer`; how a test connects a client or runs a worker on it is `TemporalTestKit`'s documentation.
- `XPostgresTests` share one harness, in `Support/TestDatabase.swift`, that applies `XMigrations.all(…)`, the list the executable applies, and gives each test a `PostgresDatabase` per role, so a test of row-level security runs the statements the service runs, as the role that runs them.
- `X<Provider>Tests` test the provider target's mapping the same way, and the executable's readers and defaults, when tested, are in `XTests`.
- `XPostgresTests` and `XValkeyTests` fail, rather than skip, when `POSTGRES_HOST` or `VALKEY_HOST` is unset. Each names a server the test run starts, never a shared or production one, since the harness migrates it and writes as every role. No check is turned off to make CI pass.

`<project>-core`'s products are what every service trusts, so their tests prove:

| Test target | Proves |
|---|---|
| `<Project>AuthenticationTests` | The token's exact claims; the issue-and-verify round trip through `JWTIssuer(privateKey:)` and `JWTAuthenticator(publicKeys:)`, with the key's `kid` in the header; refusal of an expired token, of a `sub` that isn't a UUID and of a key the authenticator doesn't hold; the `.user` metadata provider |
| `<Project>PersistenceTests` | Both branches of `UserSettingsInterceptor`: a bound user's setting, and nothing when none is bound |
| `<Project>TransportTests` | `InternalCallerInterceptor` admits a listed RPC's caller by a DNS name in any case, refuses another caller, a certificate that names the caller only as its common name, and a call with no certificate, and passes an RPC it doesn't list |
| `<Project>EventsTests` | `EventConsumer` stores an offset only once its handler returns or rejects, retries any other error, and skips a value that doesn't decode; the readers' settings. |

`<Project>Testing` has no test target: the tests that use it prove the mocks, and every service's startup proves `<Project>Transport`'s readers.

A test target holds `Mocks/`, `Support/` for a harness or fixtures several suites share, then a file per tested type, never one per group of them:

```
Tests/
├── LoansCoreTests/         Mocks/, BorrowBookUseCaseTests.swift, …
└── LoansGRPCTests/         Mocks/, LoanServiceTests.swift, …
```

## Mocks

- A mock is named `Mock` + the protocol's name, without `Protocol` (`MockCatalogClient`, `MockBorrowBookUseCase`, `MockDatabase`), and conforms to the protocol it stands in for.
- It's hand-written: it returns, or throws, what its initializer was given. One that records its calls is a `final class` keeping them in a `Mutex`, so it stays `Sendable` without `@unchecked`. There's no mocking framework.
- A mock every service would write alike comes from a shared package's testing product instead. `<Project>Testing` holds `MockDatabase<Scope>`, which runs a transaction's closure on the scope a test gives it, and `MockAuthenticator`, which maps tokens to identities. A library whose protocols services depend on may ship such a product too.

## Troubleshooting

- A use case that starts a workflow can't be tested over a mock client: `TemporalClient` is a concrete type, so its tests run on `TemporalTestKit`'s test server ([test targets](#test-targets)).

## Prerequisites

- For `XPostgresTests` and `XValkeyTests`, Postgres 18 and Valkey 9 or later, through `POSTGRES_*` and `VALKEY_*` (the **delivery** skill's tests).
- The **architecture** skill, whose module map the test targets follow and whose protocols the mocks conform to; the **delivery** skill, whose `scripts/swift_ci.sh` runs the tests; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's `scripts/swift_ci.sh test` runs the tests with the flags CI applies.

## Limitations

- How a test connects a client or runs a worker on Temporal's test server is `TemporalTestKit`'s documentation.

## Instructions

Copy the checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. The **architecture** skill's Add a service and Add an operation, and the **temporal**, **events** and **hummingbird** skills' checklists, name this skill at their test lines; tests added or fixed on their own run the checklist below.

### Add tests

Tests for a module, a use case, a handler, a workflow or a repository.

```
- [ ] The module's test target, depending only on what test targets allows, with Mocks/ and Support/ (test targets)
- [ ] A file per tested type, proving what its row in test targets lists, over what that row names
- [ ] Postgres or Valkey tests: the shared harness, against the server the test run starts (test targets)
- [ ] Workflow tests on TemporalTestKit's test server, and a changed workflow's replay of its recorded histories (test targets)
- [ ] A hand-written mock per protocol it needs, or the shared one from <Project>Testing (mocks)
- [ ] The delivery skill's Verify
```
