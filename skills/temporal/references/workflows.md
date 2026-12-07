# Workflows

How a durable process reads on Temporal with swift-temporal-sdk: when work is a workflow, how one reads, waits and takes signals, queries and updates, how a use case starts and reaches a run, determinism, cancellation, long-lived runs, changing a workflow and recurring work. A workflow, its activity container and its named options are Core's, in `XCore/Workflows/<WorkflowName>/` (the **architecture** skill's folder layout), and use the SDK directly, with no wrapper (the **architecture** skill's what Core may link). How one is written against the SDK follows the SDK's documentation, never a form carried over from another language's SDK.

## Contents
- When work is a workflow
- A workflow
- Waiting
- Signals, queries and updates
- Starting a run from a use case
- Reaching a run
- Determinism
- Cancellation
- Long-lived runs
- Changing a workflow
- Recurring work

## When work is a workflow

Work is a workflow when it must happen even if every process restarts, and it:
- waits for time or for something to happen (a due date, a confirmation),
- retries a call that can fail for a while (a provider, another service),
- or spans several services, each step's effect owned by a different one.

A request that only needs an answer stays a synchronous RPC, and a fact other services react to on their own is an event (the **events** skill's choosing a mechanism).

Temporal's history is the workflow's state. No column mirrors a run's progress, no scanner restarts workflows from rows, and no reconciler compares the two; a loan's `status` is the loan's, written by the use cases its activities run. A record people read or page through, such as who decided what and when, is a domain table all the same, written by those use cases.

## A workflow

A workflow is a `@Workflow` struct whose `run(context:input:)` reads as the process: wait, check, act, one activity per step. `LoanWorkflow` waits for a loan's due date, marks the loan overdue, and sends the member a notice:

```swift
package import Temporal
…  // FoundationEssentials, imported as the code-style skill's Foundation section shows

/// A loan from borrowing to its due date: a book still out then makes the loan overdue,
/// and the member is sent a notice.
@Workflow
package struct LoanWorkflow {
    package struct Input: Codable, Sendable {
        package let loanID: UUID
        package let userID: UUID
        package let bookID: UUID
        package let dueDate: Date

        package init(loanID: UUID, userID: UUID, bookID: UUID, dueDate: Date) { … }
    }

    package mutating func run(context: WorkflowContext<Self>, input: Input) async throws {
        let timeUntilDue = input.dueDate.timeIntervalSince(context.now)
        let secondsToWait = max(timeUntilDue, 0)
        try await context.sleep(for: .seconds(secondsToWait))

        let markOverdueInput = LoanActivities.MarkOverdueInput(loanID: input.loanID)
        let markOverdueOutput = try await context.executeActivity(
            LoanActivities.Activities.MarkOverdue.self,
            options: .database,
            input: markOverdueInput
        )
        guard markOverdueOutput == .overdue else {
            return
        }

        let noticeInput = LoanActivities.SendOverdueNoticeInput(
            loanID: input.loanID,
            userID: input.userID,
            bookID: input.bookID
        )
        try await context.executeActivity(
            LoanActivities.Activities.SendOverdueNotice.self,
            options: .notification,
            input: noticeInput
        )
    }
}
```

- A workflow takes a nested `Input` and returns a nested `Output`, or nothing, each with an explicit initializer, so a field added later is optional and old runs still decode.
- Every payload is `Codable, Sendable`, and so is every type it holds: a workflow's input and output, a signal's, query's or update's, and an activity's. The SDK requires only `Sendable` and checks `Codable` when it converts the value, so a missing conformance compiles, then fails on every attempt. A domain enum a payload needs is mirrored as a nested enum, or, when two workflows share it, as a type directly in `Workflows/`.
- `run` is `mutating` when it or a handler changes the workflow's state.
- A step's error ends the run, except a step the run can do without, such as a notice before a later step: the workflow catches that step's `ActivityError` and carries on.
- A workflow's id derives from the business id it's about, named as [naming](../SKILL.md#naming) gives it, and is declared once, on the workflow, so a retried request reaches the same run instead of starting a second:

```swift
extension LoanWorkflow {
    /// One run per loan.
    package static func id(loanID: UUID) -> String {
        "loans-loan-\(loanID.uuidString.lowercased())"
    }
}
```

## Waiting

A run waits with `context.sleep(for:)` for time alone, and with `context.condition` for state a handler changes; `context.timeout(for:)` bounds a condition by a time. A member's extension moves a loan's due date, so `LoanWorkflow` waits for whichever comes first, and asks the loan again each time:

```swift
@Workflow
package struct LoanWorkflow {
    private var isDueDateExtended = false

    package mutating func run(context: WorkflowContext<Self>, input: Input) async throws {
        let markOverdueInput = LoanActivities.MarkOverdueInput(loanID: input.loanID)
        var markOverdueOutput = LoanActivities.MarkOverdueOutput.notDue(until: input.dueDate)
        while case .notDue(let dueDate) = markOverdueOutput {
            isDueDateExtended = false
            let timeUntilDue = dueDate.timeIntervalSince(context.now)
            let secondsToWait = max(timeUntilDue, 0)
            do {
                try await context.timeout(for: .seconds(secondsToWait)) {
                    try await context.condition { $0.isDueDateExtended }
                }
            } catch is CanceledError {
                // The due date came first.
            }

            markOverdueOutput = try await context.executeActivity(
                LoanActivities.Activities.MarkOverdue.self,
                options: .database,
                input: markOverdueInput
            )
        }
        …  // the notice, as above
    }

    /// Ends the wait, so the run reads the due date an extension moved.
    @WorkflowSignal
    package mutating func extendDueDate(input: Void) {
        isDueDateExtended = true
    }
}
```

- `context.timeout(for:)` ends its condition with `CanceledError` when the time comes first.
- A run started again after its due date doesn't wait: the time to wait is never negative.
- The run moves on from what the activity reports the use case found (`notDue(until:)`), never from a date it keeps itself.

## Signals, queries and updates

State that handlers change is the workflow's private stored properties. The macros generate the types callers name, the method's name capitalized (`LoanWorkflow.ExtendDueDate`).

| Handler | Declared as | Use |
|---|---|---|
| Signal | `@WorkflowSignal mutating func` | Something happened that the run waits for; it changes state and answers nothing |
| Query | `@WorkflowQuery func`, taking `input:` and returning a value | A person reads the run's state; it's synchronous and can't mutate, which the struct enforces |
| Update | `@WorkflowUpdate mutating func … async throws` | The answer must come from the run, which alone knows whether a step may happen now |

- A handler takes a custom input type, or `Void`, so a field added later keeps old callers working.
- A query reads a run's state for a person. A screen people page through reads a table instead ([when work is a workflow](#when-work-is-a-workflow)).

## Starting a run from a use case

A use case that starts a workflow holds the concrete `TemporalClient` and the task queue as a `String`, both from the composition root (the **executable** skill), and calls `startWorkflow(type:options:input:)` itself; the **architecture** skill's `BorrowBook` body shows it.

- `idConflictPolicy: .useExisting` joins a run in flight. `idReusePolicy` decides a start once the id's run has closed:
  - `.allowDuplicateFailedOnly` starts a failed run's work again on a new trigger, such as a retried request. `WorkflowAlreadyStartedError` then means the run completed, and the use case answers as if the start had succeeded.
  - `.rejectDuplicate` keeps a failed run from running again without a person. The error then propagates, since catching it would report unfinished work as done.
  - `.allowDuplicate` fits a subject that can come back after its run ends: the subject's next signal-with-start starts a new run, and `WorkflowAlreadyStartedError` never arises, so the start needs no `catch`.
- The start is the last step inside the use case's transaction, so a start that fails rolls its writes back and the request fails as a whole (the **architecture** skill's transactions).
- There, the start sits in an inner `do` whose `catch is WorkflowAlreadyStartedError` returns what the closure built, as `BorrowBook` returns its loan: an error that left the closure would roll the writes back. A use case that writes nothing, such as one an event handler runs, catches it in its one `do`.
- The run exists before the commit lands, and stays when the commit fails: an activity that finds no row ends it ([errors and retries](activities.md#errors-and-retries)). A workflow whose first step reads the row at once starts with a short `startDelay`.
- A start doesn't wait for the result.

A workflow an event starts or reaches (the **events** skill's consumers) takes ids, not the event's body, since events arrive more than once and out of order. Its id names the subject, so a subject has one run at a time, and each event reaches it with signal-with-start ([reaching a run](#reaching-a-run)).

## Reaching a run

A person's action on what a run waits for is a use case like any other, on its audience's database. It reaches the run by the id the workflow declares: a signal with `signalWithStartWorkflow(type:input:options:signalType:)`, an update through `temporalClient.workflowHandle(type:id:)`. `ExtendLoan` moves a loan's due date, which its run is waiting for:

```swift
let loan = try await database.withTransaction { scope in
    let extendedLoan = …  // the conditional write, with ExtendLoanCommand, or the use case's case when the loan can't be extended

    // Last in the transaction, so a signal that fails rolls the extension back.
    let workflowOptions = …  // as BorrowBook builds them
    let workflowInput = …
    _ = try await temporalClient.signalWithStartWorkflow(
        type: LoanWorkflow.self,
        input: workflowInput,
        options: workflowOptions,
        signalType: LoanWorkflow.ExtendDueDate.self
    )
    return extendedLoan
}
Logger.current.info("Loan extended", metadata: ["loanID": "\(loan.id)"])
return loan
```

The signal carries nothing: its handler ends the run's wait, and the run reads the new date through `markOverdue` ([waiting](#waiting)).

- The use case makes the change itself, as its conditional write, then signals the run, last in the same transaction. The row is the record and the signal only wakes the run, whose next activity reads the row. The caller's write stays under row-level security, and the request's values stay out of the workflow's history, which keeps every payload for as long as the namespace retains it.
- The run's correctness never rests on the signal. A run that wakes before the extension's commit lands, or at the old due date, finds the loan not due, since the transition names the due date (the **persistence** skill's repositories and statements), and waits again for the date the activity reports.
- A fact that outlives the run, such as a return, needs no signal: it stays in the database, where the activity that acts on it reads it (`markOverdue`).
- The signal follows every call that finds the row in the state it reports, a repeat included. Its handler sets a property, so a second delivery changes nothing.
- A loan's run may have failed and closed, so a signal is sent with signal-with-start under the start's id and policies, and the use case holds what a start needs: Temporal signals the run that's there, or starts it and delivers the signal, in one call.
- A run whose subject can come back after it ends reads the property its signal handler sets before it returns, and goes round again when a signal arrived during its last step.
- An update's use case authorizes the caller before sending it, and its input names the user it acts for, since the worker binds no caller. Its handler refuses by the workflow's state first, runs the write as an activity over a system use case, and answers what the run decided, which the use case maps to its cases.
- A handler whose activity fails leaves the workflow's state as it found it, and that activity's attempts are bounded (activities.md's activity options).
- Where a record's status and a run's stage are the same steps, the row holds them, and the workflow keeps only what it waits on.

## Determinism

A workflow takes the same path on every replay, on whichever worker replays it. In Swift:

| Instead of | A workflow uses |
|---|---|
| `Date.now` | `context.now` |
| `Task.sleep`, `Clock.sleep` | `context.sleep(for:)` |
| `UUID()`, `.random(in:)` | `context.randomNumberGenerator`, or a value an activity returns |
| Iterating a `Dictionary` or a `Set`, whose order changes between processes | Its keys sorted, or an array |
| `Task {}`, `Task.detached`, actors | `async let`, task groups, child workflows |
| A book's or a member's details in its input | Their ids, which an activity reads each attempt |

- Workflows and their inputs are value types; nothing in a workflow holds a reference to a service, a client or a repository.
- Payloads stay small: Temporal refuses one over 2 MB, and a history past about 10 MB slows every replay. A step that needs data reads it in an activity, as `sendOverdueNotice` reads the member and the book.

## Cancellation

A cancelled run's waits throw `CanceledError`, and its activities an `ActivityError` whose cause is one; `isTemporalCancellation` is true of both. A run that holds something another system keeps for it, such as a hold on a book, releases it in a compensating activity inside `context.withCancellationShield`, which runs even though the run is cancelled, then lets the cancellation end the run:

```swift
do {
    …  // the steps after the hold
} catch let error where error.isTemporalCancellation {
    let releaseInput = HoldActivities.ReleaseHoldInput(holdID: holdID)
    try await context.withCancellationShield {
        try await context.executeActivity(
            HoldActivities.Activities.ReleaseHold.self,
            options: .database,
            input: releaseInput
        )
    }
    throw error
}
```

A run that holds nothing lets cancellation end it, with no `catch`.

## Long-lived runs

A run that loops, or lives for months, such as one per subscription, continues as new when `context.continueAsNewSuggested` turns true, so its history stays bounded: it throws the error `context.makeContinueAsNewError(options:input:)` makes, with what the next run needs as its input, and the next run keeps the id with a fresh history.

```swift
if context.continueAsNewSuggested {
    let nextInput = Input(subscriptionID: input.subscriptionID, renewsAt: renewsAt)
    throw try await context.makeContinueAsNewError(options: .init(), input: nextInput)
}
```

`LoanWorkflow` ends with its loan, so it never needs to.

## Changing a workflow

A deploy replaces the code under every run in flight, and `LoanWorkflow`'s runs last a loan's whole period, so every change to a workflow replays the histories those runs have already written. These rules hold for every change:

- A change to the commands a workflow issues, such as an activity added, removed or reordered, or a wait changed, takes the new path behind `context.patch("<change>")` and keeps the old one. Once no run that started before the change remains, `context.deprecatePatch("<change>")` replaces the branch in one deploy, and a later deploy removes it.
- A change too large to patch is a new workflow type, which new runs start; the worker registers it beside the old one until the old one's runs have ended.
- A change to an activity's body alone, or to a payload's optional field, replays without a patch.
- `temporal.worker.buildid` labels which code a worker ran. The worker doesn't version by build id, so every worker polls every run, which is why a change must replay.
- `XCoreTests` replays each workflow's recorded histories, so a change that breaks a run in flight fails its build before it deploys (the **testing** skill's test targets).

## Recurring work

Work on a calendar is a workflow a Temporal Schedule starts.

- A service declares its schedules once, in `XCore/Workflows/XSchedules.swift`: each one's id, calendar, workflow and input, with `overlap: .skip`, so a run that outlasts its interval isn't joined by a second.
- `worker run` applies them before its `ServiceGroup` runs, over a client it opens for that step alone with `TemporalClient.connect(transport:configuration:_:)`, since a client the group runs serves no call before the group starts. It creates or updates each by its id, so every replica converges on the declared schedules (the **executable** skill's worker's root).
