---
name: testing
description: Tests Swift server packages. Use when adding or fixing tests, a test target, a stub for a repository, port or use case, tests against a real Postgres, a workflow's tests on Temporal's test server, or reviewing what a package's tests cover. Builds on Swift Testing, with a test target beside each target. Not for UI tests of apps. Applies even when the user only says tests or coverage.
---

# Testing

Tests cover what a caller can tell apart: the result, each error code, what was written, and whether it committed.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Run one suite while working, `swift test --filter BorrowBookUseCaseTests`, and the whole package at the end.
- After the conversation is compacted, load this skill again.

## Test targets

Each target has an `XTests` beside it, whose folders mirror `Sources`:

| Target | Proves | Over |
|---|---|---|
| `XTests` | Each use case's result, every error code and its writes; each policy's and model's rule | `TestDatabase` and stubs |
| `XTests/Workflows`, `WorkflowsTests` | Each path a workflow takes, and each change replaying its recorded histories | Temporal's test server, the real activities over stubs |
| `XPostgresTests` | Statements, repositories, migrations, and what each role may reach | A real Postgres |
| `X<Technology>Tests` | The adapter's requests and its errors | A local server that answers as the provider does |
| `GatewayTests` | Each route's audience, status, body and headers | `makeApplication` over stubbed use cases |
| `<Project>CoreTests`, `<Project>JWTTests` | Each shared type's checks; a token issued and read back | Nothing |

## Examples

A test's name states the behaviour, and blank lines separate arrange, act and check:

```swift
struct ReturnBookUseCaseTests {
    @Test func aLoanAlreadyReturnedIsRefused() async {
        var repository = LoanRepositoryStub()
        repository.onUpdate = { _, _ in nil }
        let useCase = ReturnBookUseCase(database: TestDatabase(loanRepository: repository))

        let input = ReturnBookUseCaseInput(loanId: UUID())
        let error = await #expect(throws: ReturnBookUseCaseError.self) {
            try await useCase(subject: subject, input: input)
        }

        #expect(error?.code == .alreadyReturned)
    }
}
```

## Fixtures

`Fixtures/` in each test target holds what its suites share:

- **Stubs**: `LoanRepositoryStub`, a struct with a closure per method. A call the test didn't choose records an issue:

  ```swift
  struct LoanRepositoryStub: LoanRepository {
      var onLoan: @Sendable (UUID) async throws -> Loan? = { _ in
          Issue.record("Unexpected call to loan(id:)")
          return nil
      }

      func loan(id: UUID) async throws -> Loan? {
          try await onLoan(id)
      }

      …
  }
  ```

  A use case's stub, `BorrowBookUseCaseStub`, is called itself, so its one closure is `onCall`. It throws the use case's error type, which a test's closure states: `{ input throws(BorrowBookUseCaseError) in … }`.

- **`TestDatabase`**: a `Database` whose every transaction reaches the same stubs.
- **`CallLog`**: records each write, and whether each transaction committed or rolled back, so one `#expect` checks the order.
- **`makeLoan(…)`**: a model with a default for every value, so a test names only what matters to it.

## Postgres

`XPostgresTests` run when `POSTGRES_TEST_PASSWORD` is set, on `POSTGRES_TEST_HOST`, and are skipped otherwise. CI always sets them.

- Each test gets a fresh database with the module's migrations and the deployment's roles and grants, so tests run in parallel.
- A test acts as a role through a transaction setting, `["role": "bookshelf_app"]`, with a user bound as a request binds one. Rows are arranged as the superuser.
- Each table's policies have a suite: what the app sees with its user, another user and none, what an administrator sees, and what the worker may do.

## Workflows

- A suite runs the workflow through the use cases that start and reach it, with its real activities over stubs, and checks the `CallLog`.
- A use case that only starts a run is tested on `.temporalTestServer`, with no worker.
- A test whose run waits for an expiry takes its own `.temporalTimeSkippingTestServer`, since awaiting moves the clock for every test that shares it.
- A workflow whose shape changed replays the histories recorded from its released versions, with `WorkflowReplayer`.

## Checklists

### Add tests

```
- [ ] The test target and its folders, mirroring the target's (Test targets)
- [ ] The stubs, TestDatabase and makeX it needs, in Fixtures/ (Fixtures)
- [ ] A test per outcome: the result, each error code, what was written and whether it committed
- [ ] A new table or policy: what each role reaches (Postgres); a workflow: each path (Workflows)
- [ ] The delivery skill's Verify
```

## Gotchas

- `TemporalClient` is a concrete type, so a use case that holds one is tested on the test server rather than over a stub.
- A stub's closure that only throws is inferred as `any Error`, and fails to compile where a typed error is expected, unless it states `throws(…)`.
- The first build of a target with workflows downloads Temporal's core library, and its first test run the test server, so both need the network.
