# Activities

The steps a workflow runs: their container, inputs, errors, retries and idempotency.

## Contents
- The container
- Reaching data
- Inputs and outputs
- Errors and retries
- Safe to repeat
- Long activities

## The container

A workflow has one `@ActivityContainer`, which holds its ports and the use cases it calls:

```swift
package import CatalogCore
package import Temporal
package import UsersCore
…  // Foundation, as the code-style skill gives it

/// The activities `LoanWorkflow` runs.
@ActivityContainer
package struct LoanActivities {
    package struct MarkOverdueInput: Codable, Sendable {
        package let loanId: UUID

        package init(loanId: UUID) { … }
    }

    /// What became of the loan: still out and now overdue, extended to a later date, or returned.
    package enum MarkOverdueOutput: Codable, Sendable {
        case overdue
        case extended(dueDate: Date)
        case returned
    }

    private let database: any LoanDatabase
    private let getBookUseCase: any GetBookUseCaseProtocol
    private let findUserByIDUseCase: any FindUserByIDUseCaseProtocol
    private let emailSender: any LoanEmailSender

    package init(…) { … }

    /// Marks the loan overdue, unless it was returned or extended first.
    @Activity
    package func markOverdue(input: MarkOverdueInput) async throws -> MarkOverdueOutput { … }

    /// Tells the member, at the address they have now.
    @Activity
    package func sendOverdueNotice(input: SendOverdueNoticeInput) async throws { … }
}
```

## Reaching data

- A module's own workflow reaches its repositories through a database port in the workflow's `Ports/`, which `XPostgres` adopts for its scope:

  ```swift
  package protocol LoanDatabase: Database where Scope: LoanActivitiesScope {}

  // LoansPostgres
  extension PersistencePostgres.PostgresDatabase: LoanDatabase where Scope == PostgresLoansScope {}
  ```

- Another module, and every module in a workflow of `Workflows`, is reached through its use case protocol.
- An activity that calls a use case builds its input, calls it and maps the answer; the rule stays in the use case.

## Inputs and outputs

- Each activity declares its own `Codable` input, and an output named for what it is, so a module's models change without changing Temporal's history.
- An input is ids and small values. What a step needs to know about a person it reads on each attempt, where the row will still exist; a deleted account's address is in the input.

## Errors and retries

The options are statics in `ActivityOptions+<Module>.swift`:

```swift
extension ActivityOptions {
    /// A step over the module's database: retried with backoff until it lands.
    static let database = ActivityOptions(
        startToCloseTimeout: .seconds(30),
        retryPolicy: RetryPolicy(initialInterval: .seconds(1), backoffCoefficient: 2, maximumInterval: .seconds(60))
    )

    /// An email: retried for a few minutes, then the run fails.
    static let email = ActivityOptions(
        startToCloseTimeout: .seconds(30),
        retryPolicy: RetryPolicy(initialInterval: .seconds(1), backoffCoefficient: 2, maximumInterval: .seconds(60), maximumAttempts: 10)
    )
}
```

- An error the activity doesn't decide on passes through unchanged: Temporal logs it and retries.
- What can't succeed again, such as an address another account took, the activity catches as the repository's or the use case's error, and throws as `ApplicationError(message:isNonRetryable: true)`.
- An outcome the process expects, such as a customer who is no user's, is the activity's answer rather than an error.

## Safe to repeat

An activity can run again after a timeout or a deploy:

- A write is conditional, an upsert, or keyed by its source.
- An email carries an idempotency key, `<kind>/<id>`, which its port hands to the provider: the run's id, or the id of the one event it reports, such as a checkout. An email a person asks for again within a run has none.

## Long activities

An activity that runs for more than a few seconds heartbeats after each page of work with where it got to, reads that back with `heartbeatDetails(as:)` on its next attempt, and checks `Task.checkCancellation()` between pages. Its options set a `heartbeatTimeout`.
