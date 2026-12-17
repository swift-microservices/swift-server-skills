---
name: temporal
description: Runs durable work on Temporal in a Swift server. Use when adding a Temporal workflow or activity, a process that writes into several modules, a background job, a delayed or scheduled task, a signal or update to a run, the worker, or changing a workflow that has runs in flight. Builds on swift-temporal-sdk, with each module's workflows beside its use cases and the ones that span modules in Workflows. Not for Temporal in other languages. Applies even when the user only says background job, or a retry that must outlive the process, in a Swift server.
---

# Temporal

Work is a workflow when it must finish even if every process restarts: it waits for time or a person, retries a call that can fail for a while, or writes into several modules. `serve` starts runs and sends them updates; `worker run` runs them.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift, and the **architecture** skill when the workflow spans modules or its use cases are new.
- After the conversation is compacted, load this skill again.

## Where a workflow lives

| It writes | It lives in | Its activities reach |
|---|---|---|
| One module's data | That module, `X/Workflows/<Process>/` | The module's repositories, through a database port, and other modules through their use cases |
| Several modules' data | `Workflows/Workflows/<Process>/` | Each module through its use cases alone |

Rules stay in use cases and policies. A workflow decides what happens next, and an activity does one thing.

## Examples

`run` reads top to bottom as the process, one activity per step, each followed by a log:

```swift
package import BookshelfCore
import Logging
package import Temporal
…  // Foundation, as the code-style skill gives it

/// An account's deletion, across every module that holds the user's data.
///
/// Credentials go first, so nobody signs in to the account again, and the user last, so a step that
/// keeps failing leaves the account findable. One run per account.
@Workflow
package struct AccountDeletionWorkflow {
    package struct Input: Codable, Sendable {
        package let userId: UUID
        package let email: EmailAddress

        package init(userId: UUID, email: EmailAddress) { … }
    }

    package func run(context: WorkflowContext<Self>, input: Input) async throws {
        try await context.executeActivity(
            AccountDeletionActivities.Activities.DeleteCredentials.self,
            options: .database,
            input: AccountDeletionActivities.DeleteCredentialsInput(userId: input.userId)
        )
        Logger.current.info("Credentials deleted")

        …  // DeleteUserLoans, then DeleteUser, the same way

        try await context.executeActivity(
            AccountDeletionActivities.Activities.SendAccountDeletedNotice.self,
            options: .email,
            input: AccountDeletionActivities.SendAccountDeletedNoticeInput(
                email: input.email,
                idempotencyKey: "account-deleted/\(context.info.runID)"
            )
        )
        Logger.current.info("Account deleted notice sent")
    }
}

extension AccountDeletionWorkflow {
    /// One run per account.
    package static func id(userId: UUID) -> String {
        "account-deletion-\(userId.uuidString.lowercased())"
    }
}
```

## Naming

| Kind | Name | Example |
|---|---|---|
| Workflow, its container | `<Process>Workflow`, `<Process>Activities` | `LoanWorkflow`, `LoanActivities` |
| Activity, its input | A verb, unique across containers; `<Activity>Input` | `markOverdue(input:)`, `MarkOverdueInput` |
| Activity options | The kind of step | `.database`, `.email` |
| Workflow id | `<module>-<process>-<subject>`; a process of `Workflows` has no module | `loans-loan-<loan id>`, `account-deletion-<user id>` |
| Schedule id | The process | `identity-cleanup` |
| Task queue | The project, for every module | `bookshelf` |

## Checklists

### Add a workflow

```
- [ ] Where it lives, its id, and what starts it (Where a workflow lives, Naming)
- [ ] The workflow: run, and its updates with their validators if it waits for a person (workflows.md)
- [ ] Its activities: one container over ports and use case protocols, each activity safe to repeat (activities.md)
- [ ] In Workflows: a system use case in each module it writes (the architecture skill's use cases); in a module: its database port (activities.md#reaching-data)
- [ ] The use case that starts it, and one per update it takes (workflows.md#starting-a-run, workflows.md#reaching-a-run)
- [ ] The worker: its container and type registered, and its schedule if it has one (worker.md)
- [ ] Tests: each path on the test server (the testing skill)
- [ ] The delivery skill's Verify
```

### Change a workflow

```
- [ ] Whether runs in flight replay the change (workflows.md#changing-a-workflow)
- [ ] A patch around a changed step, or a new workflow type
- [ ] The recorded histories replay (the testing skill)
- [ ] The delivery skill's Verify
```

## Gotchas

- Workflow code is replayed, so the clock, `UUID()`, randomness, I/O, and iterating a `Dictionary` or `Set` break it. Time is `context.now`; anything random or external comes from the input or an activity.
- Temporal checks `Codable` at run time: a payload holding a type that lacks it compiles, then fails on every attempt.
- The worker's `gracefulShutdownPeriod` defaults to zero, so each deploy cuts activities off and runs their effects again ([the worker](references/worker.md#the-worker)).
- A client without `temporal.client.namespace` starts its runs in the namespace named `default`, with no error, and no worker takes them ([the connection](references/worker.md#the-connection)).
- Temporal stores every payload and error unencrypted: a password travels as its hash, only a short-lived code or link token the run emails travels plain, and an error carries no one's data.
- A run that returns while an update is still acting drops it: the run waits for `context.allHandlersFinished` before it acts on the update.

## References

| Reference | Read when |
|---|---|
| [workflows.md](references/workflows.md) | A workflow that waits, its updates, starting and reaching a run, changing one |
| [activities.md](references/activities.md) | An activity container, its inputs, errors, retries and idempotency |
| [worker.md](references/worker.md) | The worker, the client, their connection, a schedule |
