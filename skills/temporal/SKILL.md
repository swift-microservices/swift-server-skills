---
name: temporal
description: Runs durable work on Temporal in a Swift server. Use when adding a durable or delayed process, a background job, a Temporal workflow or activity, a schedule, a signal or update to a run, the worker, or changing a workflow that has runs in flight. Builds on swift-temporal-sdk, with workflows in Core's Workflows/ started from use cases after their commit. Not for Temporal in other languages. Applies even when the user only says background job or retry.
---

# Temporal

## Purpose

Decides how durable work runs on Temporal: when work is a workflow, how a use case starts and reaches a run, how workflows and activities read, activity options, changing a workflow, recurring work and the worker. Where Temporal sits in a service's targets, and the worker's composition root, are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `LoanWorkflow` and `LoanActivities`, `ExtendLoan`, which signals a run, and the `loans-send-due-reminders` schedule's `SendDueRemindersWorkflow`.

## Troubleshooting

- Temporal checks `Codable` only at run time: every workflow and activity payload, and each type it holds, is `Codable, Sendable` ([workflows](references/workflows.md#a-workflow)).
- Workflow code is replayed: the clock, `UUID()`, randomness, `Task.sleep(for:)` or any I/O breaks it ([determinism](references/workflows.md#determinism)).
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
| [checklists.md](references/checklists.md) | Every task: its checklist |
| [workflows.md](references/workflows.md) | A workflow, activity container or worker; starting or reaching a run |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response, with the **architecture** skill's Verify lines in place of its final item, and tick each item as it's done. A line naming a sibling skill loads it there.

| Checklist | When |
|---|---|
| [Add a durable process](references/checklists.md#add-a-durable-process) | Work that waits, retries or spans services |
