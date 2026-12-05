---
name: events
description: Publishes facts between Swift services. Use when another service must react to a change, adding an event or its topic, an outbox and its relay, a consumer and its event handler, the events' driver, or choosing between an event, a workflow and an RPC. Builds on swift-events over its Kafka or Valkey driver, with Protobuf payloads published from a transactional outbox. Not for in-app notifications or push messages. Applies even when the user only says Kafka, streams, pub/sub or messaging.
---

# Events

## Purpose

Decides the facts a service publishes for other services to react to, with swift-events over the driver the plan names, Kafka or Valkey: when a fact is an event rather than a call or a workflow, its contract, publishing it through the outbox, consuming it, and the worker that runs both. A backend has no events until a need in [choosing a mechanism](#choosing-a-mechanism) calls for one.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `LoanEvent`, its outbox and `PublishLoanEventsUseCase`; Catalog's `LoanEventHandler` over `RecordBookBorrow`, which counts borrows.

## Choosing a mechanism

Each need between processes has one mechanism. Ask in this order, and take the first yes:

| Question | Mechanism |
|---|---|
| Does the caller need the owner's answer to go on? | Unary gRPC to the owner (the **architecture** skill's how services talk) |
| Must this service see the work through: wait for a time or a signal, retry until it lands, compensate, or take steps in other services? | A workflow it starts (the **temporal** skill's workflows) |
| Has something happened to this service's data that other services react to, each on its own? | An event |

The last two split on who owns what follows:
- A workflow is work with an owner. Its service names every step and every service it calls, knows when the work is done, and acts when it fails. Loans must send the overdue notice after the due date and know whether it went out, so the notice is `LoanWorkflow`'s.
- An event is a fact with no owner of what follows. The publisher records what happened and is done: it never waits for a consumer, names one, or learns whether one succeeded. Each consumer's reaction, and its failure, is the consumer's own, and a new consumer subscribes without a change to the publisher.

In Bookshelf:

| Need | Mechanism | Not the other, because |
|---|---|---|
| Mark a loan overdue at its due date and send a notice | `LoanWorkflow` | An event has no timer, and Loans must know when the notice fails |
| Order Catalog's books by how often they're borrowed | Loans' `LoanEvent`, which Catalog counts | Catalog calling Loans would close a cycle with Loans' calls to Catalog, and a workflow in Loans would have to name Catalog, then every later consumer |
| Feed loans to a warehouse or a search index | The same `LoanEvent` | Consumers arrive and leave without a change to Loans, and a new one reads the topic from its oldest event |
| Whether a book exists when a member borrows it | `GetBook` on Catalog's internal service | A consumer's copy lags its owner, so a decision that must see the owner's current state asks the owner |

- A topic is never a work queue. An event that one consumer must see through with retries, backoff or waits is a workflow: a consumer retries only in place, holding what its driver orders behind the one event, and has no timers.
- Temporal is never an event bus. A workflow never starts or signals runs in another service's namespace (the **temporal** skill's namespaces and task queues), and a stream of facts would grow a run's history without bound.
- They meet at a service's boundary: an event crosses between services, and a consumer whose reaction waits, retries a remote call or spans services starts a workflow of its own from the event ([consumers](references/consumers.md)).
- A step inside one service is never an event: it's a use case's transaction, or a workflow's activity.

## Publishing and consuming

- An event is a `<Resource>Event` message in its publisher's proto package, on one topic per resource, carrying ids and never personal data ([contract](references/contract.md)).
- The use case that makes a change records its event in the same transaction, into the service's outbox, and the worker's relay publishes it ([the outbox](references/outbox.md)).
- A consumer is an event handler in its service's Core, in `Events/`, over a system use case that is safe to run twice, since an event arrives more than once and out of order ([consumers](references/consumers.md)).
- Core links `Events` and no driver, so nothing in it names a broker. The worker's root alone builds the driver's publishers and subscribers, so a change of driver touches the root alone ([the driver](references/transport.md#the-driver)).
- The relay and the consumers run in the service's worker process ([the worker](references/transport.md#the-worker)).

## Naming

| Kind | Name | Example |
|---|---|---|
| Event, its kinds | `<Resource>Event` in `<project>/<x>/v1/events.proto`, and a Core model of the same name; `<Resource>EventKind`, whose cases are facts in the past tense | `LoanEvent`, `LOAN_EVENT_KIND_BORROWED`, `LoanEventKind.borrowed` |
| Topic, its configuration key | `<project>.<x>.v1.<resource>-events`; `events.topics.<resource>Events` | `bookshelf.loans.v1.loan-events`; `events.topics.loanEvents` |
| Outbox and relay | Table `<resource>_event_outbox`; repository `<Resource>EventRepository`, its command `Record<Resource>EventCommand`; `Publish<Resource>EventsUseCase` over `any EventPublisher`; the encoding `Event+<Resource>Event.swift` | `loan_event_outbox`, `PublishLoanEventsUseCase`, `Event+LoanEvent.swift` |
| Event handler, consumer group, the driver's user | `<Resource>EventHandler`, in the consuming service's Core; group and user `<x>` | `LoanEventHandler` in `CatalogCore`; `catalog` |

## Troubleshooting

- An event published after its commit, not from the outbox, is lost if the process stops first ([the outbox](references/outbox.md)).
- In a modular monolith, a topic's relay built before its handlers subscribe publishes to no one, and the events are dropped ([in process](references/transport.md#in-process)).

## Prerequisites

- The **architecture** skill, whose targets and stack this skill builds on and whose system use cases its handlers run; the **executable** skill, whose worker root runs the relay and the consumers; the **delivery** skill, whose Verify ends every change; and the **code-style** skill, which every file in `Sources/` follows.
- The **grpc** skill, whose contract rules every event's message follows, and on the Valkey driver the **persistence** skill, whose Valkey client the driver borrows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- Running the broker and creating its users and ACLs are the deployment's; this skill fixes what each process presents and checks (the **security** skill's trust model).

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [contract.md](references/contract.md) | An event's message, its kinds, its topic, what it carries |
| [outbox.md](references/outbox.md) | Recording an event in a use case's transaction; the relay, its publisher and the event's encoding |
| [consumers.md](references/consumers.md) | An event handler, the use case it runs, what it skips |
| [transport.md](references/transport.md) | Choosing the driver; the worker's Events section; how each driver connects, its user and what it promises; events inside a modular monolith |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Add an event](references/checklists.md#add-an-event) | A fact other services react to |
