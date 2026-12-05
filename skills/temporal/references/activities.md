# Activities

The steps a workflow runs on the worker: an activity container and what it holds, an activity's inputs and outputs, how it maps errors and which ones Temporal retries, its named options, heartbeats and cancellation, and why each runs safely twice.

## Contents
- An activity container
- Inputs and outputs
- Errors and retries
- Activity options
- Heartbeats and cancellation
- Running twice

## An activity container

An activity container is an inbound adapter that lives in Core, the worker's counterpart to a gRPC service: it holds use cases and ports, and maps their errors. There is one container per workflow, named after it. An activity several workflows share gets its own small container, named for its step, in `Workflows/`.

```swift
package import Temporal
…  // FoundationEssentials, imported as the code-style skill's Foundation section shows

/// The loan workflow's side effects, each over a use case or a port.
@ActivityContainer
package struct LoanActivities {
    private let markLoanOverdueUseCase: any MarkLoanOverdueUseCaseProtocol
    private let identityClient: any IdentityClient
    private let catalogClient: any CatalogClient
    private let noticeSender: any NoticeSender

    package init(…) {
        …
    }

    // MARK: - Mark the loan overdue

    package struct MarkOverdueInput: Codable, Sendable {
        package let loanID: UUID

        package init(loanID: UUID) { … }
    }

    package enum MarkOverdueOutput: Codable, Equatable, Sendable {
        case notDue(until: Date)
        case overdue
        case returned
    }

    /// Reports the loan as the use case left it: one extended in the meantime isn't due yet,
    /// and one returned stays returned.
    @Activity
    package func markOverdue(input: MarkOverdueInput) async throws -> MarkOverdueOutput {
        do {
            let markLoanOverdueInput = MarkLoanOverdueUseCaseInput(loanID: input.loanID)
            let loan = try await markLoanOverdueUseCase(input: markLoanOverdueInput)
            switch loan.status {
            case .active:
                return .notDue(until: loan.dueDate)
            case .overdue:
                return .overdue
            case .returned:
                return .returned
            }
        } catch {
            switch error {
            case .loanNotFound:
                throw ApplicationError(message: "The loan does not exist.", type: "LoanNotFound", isNonRetryable: true)
            case .unknown:
                throw error
            }
        }
    }
}
```

- A container is injected only with use case protocols (`any MarkLoanOverdueUseCaseProtocol`) and port protocols (`any CatalogClient`), plus a `Logger` if needed. It never receives a repository, a database or scope, a concrete adapter type, `TemporalClient` or configuration.
- An activity runs a system use case (the **architecture** skill's system use cases) when the step reads or writes this service's data, on the worker's database, and calls a port when the step is one effect another system owns; a use case that would only forward to the port adds nothing.
- It makes no business decision: the use case decides, and the activity reports what it decided, never discarding what the use case returned, since the workflow's next step depends on that answer.
- Activities are registered by name, the method's name capitalized (`MarkOverdue`). Every activity is a regular one: a local activity skips the task queue and loses its durability between steps, which no step here needs.

## Inputs and outputs

- An activity's input is a small struct nested in the container, named for the activity (`MarkOverdueInput`), holding ids and values, never commands; the activity builds what the use case or port takes.
- It returns a primitive or a small nested output holding only what the workflow reads (`MarkOverdueOutput`), never a domain model, which isn't `Codable`.
- It reads what a step needs on every attempt, so the workflow's history holds no copy:

```swift
/// Reads the member and the book on every attempt, so the workflow's history holds neither.
@Activity
package func sendOverdueNotice(input: SendOverdueNoticeInput) async throws {
    let member = …  // from identityClient, on every attempt; a missing member is a non-retryable ApplicationError
    let book = …  // from catalogClient, the same way

    let idempotencyKey = "loans-overdue-notice-\(input.loanID.uuidString.lowercased())"
    try await noticeSender.sendOverdueNotice(member: member, book: book, idempotencyKey: idempotencyKey)
}
```

## Errors and retries

An activity maps its use case's error as a handler does (the **code-style** skill's errors): one `do`, and a `switch` over every case with no `default`. What a case becomes decides whether Temporal tries again:

| The step failed because | Temporal | The activity throws |
|---|---|---|
| A network error, a timeout, a rate limit, or a provider or service briefly unavailable | Retries, with backoff | The error, unchanged |
| The input is invalid, a rule refuses it, the resource is missing, or credentials are refused | Stops | `ApplicationError(message:type:isNonRetryable: true)`, its `type` naming the case |

- A case no retry can change is non-retryable, or the run retries it until its options give up. A case a retry can change is never non-retryable, or a brief outage fails the run.
- An activity never catches an error to return a fallback the use case didn't decide.

## Activity options

Named once per target, in `ActivityOptions+X.swift` in the folder of the first workflow that needs them, and used by name in every workflow of the target:

```swift
extension ActivityOptions {
    /// A write to this service's database: retried with backoff until it lands.
    static let database = ActivityOptions(
        startToCloseTimeout: .seconds(30),
        retryPolicy: RetryPolicy(initialInterval: .seconds(1), backoffCoefficient: 2, maximumInterval: .seconds(60))
    )

    /// A message to a member: a few attempts, then the run fails and the loan stays as recorded.
    static let notification = ActivityOptions(
        startToCloseTimeout: .seconds(30),
        retryPolicy: RetryPolicy(
            initialInterval: .seconds(1),
            backoffCoefficient: 2,
            maximumInterval: .seconds(30),
            maximumAttempts: 5
        )
    )

    /// A pass over many rows: a heartbeat every page, so a stuck or cancelled pass is noticed within a minute.
    static let batch = ActivityOptions(
        startToCloseTimeout: .seconds(1_800),
        heartbeatTimeout: .seconds(60),
        retryPolicy: RetryPolicy(initialInterval: .seconds(1), backoffCoefficient: 2, maximumInterval: .seconds(60))
    )
}
```

- A write to the service's own data retries until it lands. Only an effect that loses its worth when late, such as a notice, and a step a caller waits on inside an update, take `maximumAttempts`.
- An activity that runs longer than a few seconds takes a `heartbeatTimeout`, and heartbeats within it ([heartbeats and cancellation](#heartbeats-and-cancellation)).

## Heartbeats and cancellation

An activity learns it was cancelled only through its heartbeats, so one that runs longer than a few seconds heartbeats as it goes, and records where it got to, which the next attempt resumes from. `sendDueReminders` reminds members of the loans due tomorrow, a page at a time:

```swift
/// Reminds the members of every loan due on the day, a page at a time, resuming after the last
/// page an earlier attempt finished.
@Activity
package func sendDueReminders(input: SendDueRemindersInput) async throws {
    let activityContext = ActivityExecutionContext.current
    var lastLoanID = try await activityContext?.info.heartbeatDetails(as: UUID.self)
    repeat {
        try Task.checkCancellation()
        let pageInput = SendDueRemindersUseCaseInput(dueOn: input.dueOn, after: lastLoanID)
        lastLoanID = try await sendDueRemindersUseCase(input: pageInput)  // its errors mapped as markOverdue's are
        activityContext?.heartbeat(details: lastLoanID)
    } while lastLoanID != nil
}
```

- A cancelled activity's heartbeat cancels its task, and `Task.checkCancellation()` ends the activity between pages, so a cancelled run doesn't wait for the pass to finish.
- The heartbeat's details hold a key, never a page of data: they're a payload like any other.

## Running twice

An activity can run more than once, after a timeout or a worker's restart, so each one is safe to run twice:

- Writes are conditional or keyed, so a second run finds the work done and reports it.
- External effects carry an idempotency key derived from the workflow's subject (`loans-overdue-notice-<loan id>`). When one subject gets the effect more than once, such as a member's successive reset codes, the key adds the effect's own stored id: never a value made at send time, which a retry wouldn't repeat, and never a secret or part of one.
