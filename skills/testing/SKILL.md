---
name: testing
description: Tests Swift server packages. Use when adding or fixing tests, a test target, a mock for a repository, port or use case, tests against a real Postgres or Valkey, a workflow's tests on Temporal's test server, or reviewing a package's tests. Builds on Swift Testing, with a test target beside each target. Not for UI tests of apps. Applies even when the user only says tests or coverage.
---

# Testing

## Purpose

Decides how a Swift server package is tested: its test targets, what each proves and over what, and its mocks. Tests follow the package map. The **code-style** skill's style governs `Sources/`, and its formatting every Swift file; the test code in `Tests/` uses Swift Testing: `@Test`, `#expect`, traits and parameterized cases.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `LoansCoreTests` and `LoansGRPCTests` for a service, and `bookshelf-core`'s test targets for what every service trusts.

## Test targets

Each target has a test target, except `<Project>Testing`, `<project>-protos`' targets and an executable with no readers worth testing. It depends on that target, the targets whose types its tests name (`XCore` for an adapter's), and the mocks it needs, never another adapter or the executable. What each target proves, and over what, is in [test-targets.md](references/test-targets.md).

- A test runs only its target's code, over mocks of the rest: a handler's test doesn't build a use case, and a use case's test never reaches Postgres.
- `XPostgresTests` and `XValkeyTests` fail, rather than skip, when `POSTGRES_HOST` or `VALKEY_HOST` is unset. Each names a server the test run starts, never a shared or production one, since the harness creates its roles, migrates it and writes as every role. No check is turned off to make CI pass.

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

- A use case that starts a workflow can't be tested over a mock client: `TemporalClient` is a concrete type, so its tests run on `TemporalTestKit`'s test server ([a service's test targets](references/test-targets.md#a-services-test-targets)).

## Prerequisites

- For `XPostgresTests` and `XValkeyTests`, Postgres 18 and Valkey 9 or later, through `POSTGRES_*` and `VALKEY_*` (the **delivery** skill's tests).
- The **architecture** skill, whose package map the test targets follow and whose protocols the mocks conform to; the **delivery** skill, whose `scripts/swift_ci.sh` runs the tests; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's `scripts/swift_ci.sh test` runs the tests with the flags CI applies.

## Limitations

- How a test connects a client or runs a worker on Temporal's test server is `TemporalTestKit`'s documentation.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [test-targets.md](references/test-targets.md) | Adding or reviewing a test target: what it proves and over what, the Postgres harness, `<project>-core`'s tests |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **architecture** skill's Add a service and Add an operation run Add tests, as do tests added or fixed on their own; the **temporal**, **events** and **hummingbird** skills' checklists name this skill at their test lines. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Add tests](references/checklists.md#add-tests) | Tests for a target, a use case, a handler, a workflow or a repository |
