# Workflows

A workflow that waits, its updates, how a use case starts and reaches a run, and how a workflow changes.

## Contents
- A workflow that waits
- Signals, queries and updates
- Starting a run
- Reaching a run
- Child workflows and long runs
- Changing a workflow

## A workflow that waits

`PasswordResetWorkflow` emails a code and waits for it until it expires. Its state is a private `State`, which an update moves:

```swift
@Workflow
package struct PasswordResetWorkflow {
    private enum State {
        case awaitingCode
        case reset
        case expired
    }

    private let input: Input
    private var state = State.awaitingCode
    private var remainingAttempts: Int

    package init(input: Input) { … }

    package mutating func run(context: WorkflowContext<Self>, input: Input) async throws {
        …  // the code's email

        // Waits for `confirm` until the code expires.
        let seconds = max(input.expirationDate.timeIntervalSince(context.now), 0)
        do {
            try await context.timeout(for: .seconds(seconds)) {
                try await context.condition { $0.state == .reset }
            }
        } catch is CanceledError {
            state = .expired
        }

        // A reset already setting the password finishes first.
        try await context.condition { context.allHandlersFinished }

        guard state == .reset else {
            Logger.current.info("Password reset code expired")
            return
        }
        …  // the notice that the password changed
    }

    /// Sets the password, or spends an attempt on a wrong code.
    @WorkflowUpdate(validator: "validateConfirm")
    package mutating func confirm(context: WorkflowContext<Self>, input: ConfirmInput) async throws {
        guard input.code == self.input.code else {
            remainingAttempts -= 1
            throw ApplicationError(message: "The code is wrong.")
        }
        …  // the activity that sets the password
        state = .reset
    }

    /// Refuses a code the reset no longer takes, before it reaches the history.
    package func validateConfirm(input: ConfirmInput) throws {
        guard state == .awaitingCode, remainingAttempts > 0 else {
            throw ApplicationError(message: "The reset no longer takes a code.")
        }
    }
}
```

- A wait for time alone is `context.sleep(for:)`. A wait for either time or a person is `context.timeout(for:)` around `context.condition`, whose `CanceledError` means the time came first.
- The time left is computed from `context.now` and is at least zero, so a run started late acts at once.
- A run waiting on a date people can move reads the row again when it wakes: `LoanWorkflow` marks the loan overdue through a conditional write, and waits again when the activity answers a later due date.
- An `Input` is nested, `Codable` and `Sendable`, with an explicit initializer. A field added later is optional, so runs in flight still decode.

## Signals, queries and updates

| Handler | For |
|---|---|
| Update, `@WorkflowUpdate` | A person's action whose answer only the run knows; its validator refuses what doesn't apply |
| Signal, `@WorkflowSignal` | Something happened that the run waits for; nobody needs an answer |
| Query, `@WorkflowQuery` | Reading the run's state |

A handler takes one input type. A status people page through is a column, which an activity writes.

## Starting a run

A use case holds `TemporalClient` and the task queue, and starts the run by the workflow's own id:

```swift
let options = WorkflowOptions(
    id: PasswordResetWorkflow.id(userId: user.id),
    taskQueue: taskQueue,
    idConflictPolicy: .useExisting
)
let workflowInput = PasswordResetWorkflow.Input(…)
let handle = try await temporalClient.startWorkflow(type: PasswordResetWorkflow.self, options: options, input: workflowInput)
Logger.current.info("Password reset workflow started", metadata: ["workflowId": "\(handle.id)"])
```

| Wanted | Policy |
|---|---|
| A second request joins the run in flight | `idConflictPolicy: .useExisting` |
| The newest request replaces it, such as a new link | `idConflictPolicy: .terminateExisting` |
| Once done, done: a repeated trigger changes nothing | `idReusePolicy: .allowDuplicateFailedOnly` with `idConflictPolicy: .useExisting`, where `WorkflowAlreadyStartedError` means it already completed |

- A workflow's id names its subject, one run per subject. An id holds no personal data: a registration's, whose subject is an address, is the address's SHA-256.
- A start that belongs with a write goes last in its transaction (the **architecture** skill's transactions). The run may then begin before the commit, so its first activity treats a missing row as retryable or the run waits first, as `LoanWorkflow` does.
- A trigger that can repeat or come late, such as a webhook, passes only an id, and the run reads the live state itself.

## Reaching a run

A use case per update finds the run by the same id and maps what can go wrong:

```swift
do {
    let handle = temporalClient.workflowHandle(
        type: PasswordResetWorkflow.self,
        id: PasswordResetWorkflow.id(userId: user.id)
    )
    let updateInput = PasswordResetWorkflow.ConfirmInput(code: input.code, passwordHash: passwordHash)
    try await handle.executeUpdate(updateType: PasswordResetWorkflow.Confirm.self, input: updateInput)
} catch is WorkflowUpdateFailedError {
    // The code is wrong, or the reset no longer takes one.
    throw ConfirmPasswordResetUseCaseError(code: .invalidCode)
} catch let error as RPCError where error.code == .notFound {
    // No reset is waiting.
    throw ConfirmPasswordResetUseCaseError(code: .invalidCode)
} catch {
    throw ConfirmPasswordResetUseCaseError(code: .internal, cause: error)
}
```

The use case authorizes the caller before it sends the update: the worker binds no user.

## Child workflows and long runs

- A process that another one includes is a child: `context.executeChildWorkflow(SubscriptionWorkflow.self, options:input:)`, whose output says what it decided.
- A run that loops or lives for months continues as new once `context.continueAsNewSuggested` is true, by throwing `context.makeContinueAsNewError(options:input:)`.
- A run that holds something for a time releases it in an activity inside `context.withCancellationShield`, in the `catch` whose `error.isTemporalCancellation` is true, then rethrows.

## Changing a workflow

A deploy replaces the code under every run in flight, and each replays its history:

- A change to the steps a workflow takes, such as an activity added, removed or reordered, goes behind `context.patch("<change>")`, with the old path kept. When no run from before it remains, `context.deprecatePatch("<change>")` replaces the branch, and a later deploy removes it.
- A change too large to patch is a new workflow type, registered beside the old one until its runs end.
- A change to an activity's body, or a new optional field, replays as it is.
