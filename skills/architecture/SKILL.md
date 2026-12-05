---
name: architecture
description: Architects and checks Swift server backends. Use when planning a Swift backend, choosing between microservices and a modular monolith, splitting it into services or modules, adding a service, a module or an operation across its packages, writing a use case, domain model, error, repository or port, drawing a Swift server's module boundaries, laying out its packages and targets or writing its Package.swift, placing and naming its files, or reviewing a Swift server's architecture. Builds them as gRPC microservices, a Swift package per service, or as a modular monolith in one package, behind a Hummingbird gateway, with Postgres row-level security, Valkey and Temporal. Not for iOS, macOS or SwiftUI apps. Applies even when the user doesn't name the architecture.
---

# Architecture

## Purpose

Decides whether a Swift backend is microservices or a modular monolith, how it splits into services or modules, who owns what, and where each piece lives: the plan, the packages and their targets, what each target may import, the folders and names that place every file, and Core's use cases, models and ports. What goes inside the other targets is a sibling's: each adapter its technology's skill, the executable the **executable** skill's. A backend built another way, such as one on another HTTP framework or a monolith without these modules, keeps its framework, transports and module layout: it takes only this skill's [use cases](references/use-cases.md) and [models](references/models.md) and the **code-style** skill's style, and gRPC, the gateway, Temporal or events only when the user asks to adopt this architecture.

## Examples

In names, `X` stands for the service in a target (`LoansCore`) and for what a type is named after (`BorrowBookUseCase`, `LoanRepository`); `<Project>` and `<project>` stand for the project's name. Examples are Bookshelf, a lending library, whose names teach the shapes; a user's plan, code and review use the user's own names and state the rule itself, never "as Bookshelf does":

| Package | Holds |
|---|---|
| `bookshelf-identity` | Accounts, sessions, branches and their librarians; issues every access token; reset codes in Valkey; members for other services |
| `bookshelf-catalog` | Books: anyone reads, administrators edit, Loans looks up internally; counts borrows from Loans' events |
| `bookshelf-loans` | A member's loans, a tenant table a branch's librarians read too; a workflow marks a loan overdue and sends a notice |
| `bookshelf-gateway` | The public HTTP API over the services' gRPC contracts |
| `bookshelf-core` | `BookshelfAuthentication`, `BookshelfPersistence`, `BookshelfTransport`, `BookshelfEvents`, `BookshelfTesting` |
| `bookshelf-protos` | `IdentityProtos`, `CatalogProtos`, `LoansProtos` |

## The shape

```
Clients ── HTTPS ──► edge (TLS ends) ── HTTP ──► Gateway (Hummingbird, OpenAPI)
Gateway ── gRPC, mTLS, the caller's JWT ──► each service's XService
Service, worker ── gRPC, mTLS ──► another service's XInternalService
Service, worker ──► Temporal, and its own Postgres, as the plan's answers set
Worker ── TLS ──► the events' driver, Kafka or Valkey
```

A modular monolith is the same shape in one package and one executable: each service is a module, a group of the same targets, whose calls stay in process, and every rule on a service holds for a module ([a modular monolith](references/monolith.md)). The plan recommends one of the two and asks.

## A service's package

```
<project>-x
├── XCore         models, errors, repository protocols and commands, ports, use cases, workflows, activity containers, event handlers
├── XPostgres     a scope per database role, repositories, statements, migrations
├── XGRPC         XService and XInternalService, Protobuf conversions, gRPC clients for Core's ports
├── XValkey       repositories for short-lived values
├── X<Provider>   a third-party API behind a Core port (LoansResend); a broker's client the same way (XKafka)
└── X             executable: commands, configuration defaults, migrations, composition roots
```

A service has only the targets it needs, each importing only what [its row](references/packages.md#the-targets-of-a-service) lists. XCore is the domain layer, and links an external dependency when the project commits to it as a framework, such as `Logging`, `Events`, or `Temporal` in a service with workflows ([what Core may link](references/packages.md#what-core-may-link)). Hard rules:
- Adapter targets never import each other or Temporal, so each swaps or tests alone; the executable hands one to another through Core's protocols.
- Generated contract types never leave XGRPC, the gateway's HTTP target, executables and, for an event's message, XCore's `Events/`, so a contract change touches only conversions.
- Only an executable reads configuration, builds clients and runs the `ServiceGroup`, so wiring lives in one place and the code below it takes typed values.
- No service reads another's database; data crosses services only through contracts, so each owner changes its schema alone.

## Who owns what

| Concern | Owner |
|---|---|
| Business rules, authorization decisions, what an error means | The use case, in XCore ([use cases](references/use-cases.md)); adapters only convert and delegate |
| What a service knows about another's data | A model in an XCore folder named for the owning service (`LoansCore/Catalog/`), never in `Ports/` |
| Protobuf ↔ domain, HTTP ↔ protobuf | `Protobuf/` in XGRPC and in XCore's `Events/`; the gateway's `Schemas/` |
| Messages between processes; the public API | `<project>-protos`; the gateway's OpenAPI document |
| Who the caller is | The token, verified by the gateway and again by each service (the **authentication** skill) |
| Tenant isolation | Row-level security; `<Project>Persistence` binds the caller per transaction, and each audience's use cases run as its database role (the **persistence** skill) |
| Durable, delayed or multi-service work | A Temporal workflow in XCore's `Workflows/` (the **temporal** skill) |
| Facts other services react to | An event (the **events** skill) |
| What every service needs identically | `<project>-core`: identity, tenant binding, transport readers, `<Project>Events` |

## The established way

No task's solution is invented: the agent finds its standard, then an implementation to adopt, copy or port, and writes one from scratch only when none can be brought into line with the standard ([building the established way](references/system.md#building-the-established-way)).

## Code style

Every Swift file in `Sources/` follows the **code-style** skill. Load it before writing or reviewing Swift; this skill doesn't restate it.

## Troubleshooting

- A target that imports a product it reaches only through another dependency, such as `GRPCCore` through `LoansCore`, builds until that dependency drops it, then fails ([Package.swift template](references/packages.md#packageswift-template)).
- A Foundation trait left on in one package's declaration of a dependency turns it on for the whole graph, since traits unify, and links full Foundation into every binary ([traits and Foundation](references/packages.md#traits-and-foundation)).
- A remote call inside `withTransaction`, other than the durable effect last in it, holds a pooled connection for as long as the call waits, so a slow upstream drains the pool and every request stalls ([transactions](references/transactions.md)).
- A rule over a count, such as the loan limit, without the lock lets two concurrent requests both pass: `SELECT … FOR UPDATE` locks only rows that already exist ([transactions](references/transactions.md)).

## Prerequisites

- The sibling skills **code-style**, which every file in `Sources/` follows; **persistence**, for Postgres and Valkey; **grpc**, for contracts and handlers; **events**, for events and their driver; **temporal**, for workflows; **hummingbird**, for the gateway; **executable**, for commands, composition roots and shutdown; **configuration**, for settings; **observability**, for logs, metrics, traces and health; **testing**, for test targets and mocks; **authentication**, for users and their tokens; **security**, for TLS, certificates and secrets; and **delivery**, for Verify and each package's CI, releases and deploys.

## Available Scripts

It's in this skill's `scripts/`, runs from the package's root and exits non-zero on failure; the **delivery** skill's `scripts/swift_ci.sh` builds and tests:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/check_boundaries.sh` | The boundaries SPM can't check | `<X> <Project>` from a service's or the gateway's root, `<Project> <Project>` from a monolith's: `Loans Bookshelf` |

## Limitations

- Not covered: what [out of scope](references/system.md#out-of-scope) lists; ask the user, never invent it.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [system.md](references/system.md) | Planning, adding or splitting a service; how services talk; where data lives |
| [monolith.md](references/monolith.md) | Choosing microservices or a modular monolith; a module, its package, how modules talk, their data and processes; moving a module into a service |
| [packages.md](references/packages.md) | A package, a target's dependencies, what Core may link |
| [stack.md](references/stack.md) | A library or version, or whether one links full Foundation |
| [conventions.md](references/conventions.md) | Naming a service, a package, a target or a product, or placing a file |
| [use-cases.md](references/use-cases.md) | A use case: its files, its body, its authorization, its logging |
| [models.md](references/models.md) | A domain model, an error, a repository or its command, a page type, or a port, and their names |
| [transactions.md](references/transactions.md) | A transaction: what it holds, locks, conditional writes, versions, idempotent creates |
| [system-use-cases.md](references/system-use-cases.md) | A step an activity or an event handler runs, or one effect for both a person and the system |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **code-style** and **delivery** skills, which Verify names with this one; load each other sibling skill a line names, such as **persistence**, as that line starts, since its rules aren't in this skill and a line only names it. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. In Claude Code, each line of Add a service and Add an operation that runs another skill's checklist goes to the `swift-server-skills:builder` subagent, one line at a time, with the plan's path, the package and the line. A `swift-server-skills:reviewer` then checks the builder's files against that checklist, and its blocking and major findings go back to a builder before the next line, or to the user if a second round leaves any; the session keeps the checklist and each report. Review a backend gives each line before Findings to a reviewer, all at once, then ranks their findings and runs the build and tests itself. Without subagents, each line runs here. Add a durable process is the **temporal** skill's checklist, Add an event the **events** skill's, Add the gateway the **hummingbird** skill's, and Prepare for production the **delivery** skill's. A new backend runs Plan a backend, then each Build order line's checklist ([the plan](references/system.md#the-plan)); with no task, propose the next unticked line. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Plan a backend](references/checklists.md#plan-a-backend) | A new backend, or a change that adds or splits a service |
| [Start a project](references/checklists.md#start-a-project) | The shared packages, before the first service |
| [Add a service](references/checklists.md#add-a-service) | A new service |
| [Add an operation](references/checklists.md#add-an-operation) | An RPC, endpoint or use case |
| [Review a backend](references/checklists.md#review-a-backend) | Reviewing a backend's architecture |
