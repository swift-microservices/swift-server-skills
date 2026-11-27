---
name: temporal
description: Runs durable work on Temporal in a Swift server. Use when adding a durable or delayed process, a background job, a Temporal workflow or activity, a schedule, a signal or update to a run, the worker, or changing a workflow that has runs in flight. Builds on swift-temporal-sdk, with workflows in Core's Workflows/ started from use cases after their commit. Not for Temporal in other languages. Applies even when the user only says background job or retry.
---

# Temporal

## Purpose

Decides how durable work runs on Temporal: when work is a workflow, how workflows and activities read, how a use case starts and reaches a run, retries and heartbeats, cancellation, long-lived runs, changing a workflow, recurring work, and how the client and the worker connect. Where Temporal sits in a service's targets, and the worker's composition root, are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `LoanWorkflow` and `LoanActivities`, `ExtendLoan`, which signals a run, and the `loans-send-due-reminders` schedule's `SendDueRemindersWorkflow`.

## Troubleshooting

- Temporal checks `Codable` only at run time: every workflow and activity payload, and each type it holds, is `Codable, Sendable` ([workflows](references/workflows.md#a-workflow)).
- Workflow code is replayed: the clock, `UUID()`, randomness, `Task.sleep(for:)` or any I/O breaks it ([determinism](references/workflows.md#determinism)).
- Iterating a `Dictionary` or a `Set` in a workflow takes another order in another process, so a replay on another worker issues other commands ([determinism](references/workflows.md#determinism)).
- An activity that never heartbeats can't learn it was cancelled, and runs to its end ([heartbeats and cancellation](references/activities.md#heartbeats-and-cancellation)).
- The worker's `gracefulShutdownPeriod` defaults to zero, so every deploy cancels in-flight activities and repeats their effects (the **architecture** skill's worker's root).

## Prerequisites

- Network access for an XCore with workflows: its build fetches Temporal's sdk-core and its tests the test server (the **architecture** skill's Core's links).
- The **architecture** skill, whose shapes, composition roots, stack and Verify this skill builds on, and the **code-style** skill, which every Swift file follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/swift_ci.sh` and `scripts/check_boundaries.sh` check what this skill's code must pass.

## Limitations

- A workflow start or signal lost after its commit is recovered only by the client's retry (the **architecture** skill's transactions).

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [workflows.md](references/workflows.md) | A workflow, its waits and handlers; starting or reaching a run; determinism, cancellation, long-lived runs, changing a workflow, schedules |
| [activities.md](references/activities.md) | An activity container, an activity's errors and retries, options, heartbeats, running twice |
| [transport.md](references/transport.md) | The client and the worker: connecting, namespaces, task queues, the readers' keys |

## Instructions

Copy the task's checklist below into the response, with the **architecture** skill's Verify lines in place of its final item, and tick each item as it's done. A line naming a sibling skill loads it there. The `.md` files a checklist names are in `references/`.

### Add a durable process

Work that waits, retries or spans services.

```
- [ ] When the feature has a standard or an open choice, search online (the architecture skill's building the established way), then design it
- [ ] Design the workflow: waiting, handlers, compensation, versioning (workflows.md#changing-a-workflow)
- [ ] Each person's change: its use case writes it, then signals the run, or sends an update if only the run decides (workflows.md#reaching-a-run)
- [ ] XCore: the system use cases its activities run, adopted by the worker scope (the architecture skill's system use cases)
- [ ] XCore/Workflows/<WorkflowName>/: the workflow, its activity container over use case and port protocols, named ActivityOptions (workflows.md, activities.md)
- [ ] The use case that starts it, holding TemporalClient and the task queue, after its transaction commits, by a deterministic id
- [ ] Executable: TemporalClient and the task queue into Serve's use cases; the worker group and its Run root (transport.md)
- [ ] Tests: the workflow and the starting use case on the test server, its activities over mocks
- [ ] The architecture skill's Verify
```
