---
name: architecture
description: Architects and checks Swift server backends. Use when planning a Swift backend or splitting it into services, adding a service or an operation across its packages, writing a use case, domain model, error, repository or port, drawing a Swift server's module boundaries, laying out its packages and targets or writing its Package.swift, placing and naming its files, or reviewing a Swift server's architecture. Builds them as gRPC microservices behind a Hummingbird gateway, one Swift package per service, with Postgres row-level security, Valkey and Temporal. Not for iOS, macOS or SwiftUI apps. Applies even when the user doesn't name the architecture.
---

# Architecture

## Purpose

Decides how a Swift backend splits into services and modules, who owns what, and where each piece lives: the plan, the packages and their targets, what each target may import, the folders and names that place every file, and Core's use cases, models and ports. What goes inside the other targets is a sibling's: each adapter its technology's skill, the executable the **executable** skill's. A backend built another way, such as one on another HTTP framework or a monolith, keeps its framework, transports and module layout: it takes only this skill's [use cases](references/use-cases.md) and [models](references/models.md) and the **code-style** skill's style, and gRPC, the gateway, Temporal or events only when the user asks to adopt this architecture.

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

## A service's package

```
<project>-x
├── XCore         models, errors, repository protocols and commands, ports, use cases, workflows, activity containers
├── XPostgres     a scope per database role, repositories, statements, migrations
├── XGRPC         XService and XInternalService, Protobuf conversions, gRPC clients for Core's ports
├── XValkey       repositories for short-lived values
├── XKafka        event handlers and encoders, in XValkey on the Valkey driver
├── X<Provider>   a third-party API behind a Core port (LoansResend)
└── X             executable: commands, configuration defaults, migrations, composition roots
```

A service has only the targets it needs, each importing only what [its row](references/packages.md#the-targets-of-a-service) lists. XCore is the domain layer, and links an external dependency when the project commits to it as a framework, such as `Logging`, `Events`, or `Temporal` in a service with workflows ([what Core may link](references/packages.md#what-core-may-link)). Hard rules:
- Adapter targets never import each other or Temporal, so each swaps or tests alone; the executable hands one to another through Core's protocols.
- Generated contract types never leave XGRPC, XKafka, the gateway's HTTP target and executables, so a contract change touches only conversions.
- Only an executable reads configuration, builds clients and runs the `ServiceGroup`, so wiring lives in one place and the code below it takes typed values.
- No service reads another's database; data crosses services only through contracts, so each owner changes its schema alone.

## Who owns what

| Concern | Owner |
|---|---|
| Business rules, authorization decisions, what an error means | The use case, in XCore ([use cases](references/use-cases.md)); adapters only convert and delegate |
| What a service knows about another's data | A model in an XCore folder named for the owning service (`LoansCore/Catalog/`), never in `Ports/` |
| Protobuf ↔ domain, HTTP ↔ protobuf | `Protobuf/` in XGRPC and XKafka; the gateway's `Schemas/` |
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

- A target that imports a module it reaches only through another dependency, such as `GRPCCore` through `LoansCore`, builds until that dependency drops it, then fails ([Package.swift template](references/packages.md#packageswift-template)).
- A Foundation trait left on in one package's declaration of a dependency turns it on for the whole graph, since traits unify, and links full Foundation into every binary ([traits and Foundation](references/packages.md#traits-and-foundation)).
- A remote call inside `withTransaction`, other than the durable effect last in it, holds a pooled connection for as long as the call waits, so a slow upstream drains the pool and every request stalls ([transactions](references/transactions.md)).
- A rule over a count, such as the loan limit, without the lock lets two concurrent requests both pass: `SELECT … FOR UPDATE` locks only rows that already exist ([transactions](references/transactions.md)).

## Prerequisites

- The sibling skills **code-style**, which every file in `Sources/` follows; **persistence**, for Postgres and Valkey; **grpc**, for contracts and handlers; **events**, for events and their driver; **temporal**, for workflows; **hummingbird**, for the gateway; **executable**, for commands, composition roots and shutdown; **configuration**, for settings; **observability**, for logs, metrics, traces and health; **testing**, for test targets and mocks; **authentication**, for users and their tokens; **security**, for TLS, certificates and secrets; and **delivery**, for Verify and each package's CI, releases and deploys.

## Available Scripts

It's in this skill's `scripts/`, runs from the package's root and exits non-zero on failure; the **delivery** skill's `scripts/swift_ci.sh` builds and tests:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/check_boundaries.sh` | The boundaries SPM can't check | `<X> <Project>` from a service's or the gateway's root: `Loans Bookshelf` |

## Limitations

- Not covered: what [out of scope](references/system.md#out-of-scope) lists; ask the user, never invent it.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [system.md](references/system.md) | Planning, adding or splitting a service; how services talk; where data lives |
| [packages.md](references/packages.md) | A package, a target's dependencies, what Core may link |
| [stack.md](references/stack.md) | A library or version, or whether one links full Foundation |
| [conventions.md](references/conventions.md) | Naming a service, a package, a target or a product, or placing a file |
| [use-cases.md](references/use-cases.md) | A use case: its files, its body, its authorization, its logging |
| [models.md](references/models.md) | A domain model, an error, a repository or its command, a page type, or a port, and their names |
| [transactions.md](references/transactions.md) | A transaction: what it holds, locks, conditional writes, versions, idempotent creates |
| [system-use-cases.md](references/system-use-cases.md) | A step an activity or an event handler runs, or one effect for both a person and the system |

## Instructions

Copy the task's checklist below into the final response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, such as **persistence** or **delivery**, since its rules aren't in this skill and a line only names it; Add a durable process is the **temporal** skill's checklist, Add an event the **events** skill's, Add the gateway the **hummingbird** skill's, and Prepare for production the **delivery** skill's. A new backend runs Plan a backend, then each Build order line's checklist ([the plan](references/system.md#the-plan)); with no task, propose the next unticked line. The `.md` files a checklist names are in `references/`.

### Plan a backend

A new backend, or a change that adds or splits a service.

```
- [ ] Requirements, scale and trade-offs; each open choice searched online (system.md#building-the-established-way)
- [ ] The capabilities and the data each owns; a service per capability (system.md#splitting-a-system-into-services)
- [ ] Name each service, its target names clashing with no module in the graph
- [ ] Per service: XService RPCs by audience, XInternalService RPCs and callers with no call cycle, tables (tenant or not), workflows, events, short-lived state
- [ ] Per service: its targets and commands; its own Postgres and roles, if it stores data (system.md#data-placement)
- [ ] <project>-core's products, <project>-protos' contracts, the gateway's routes by tier
- [ ] Write the plan from system.md#the-plan; check it against the hard rules and put its questions, with Postgres's, Temporal's and the platform's setup, to the user before any code
```

### Start a project

The shared packages, before the first service.

```
- [ ] The plan's answers on certificate authorities, Postgres, Temporal and local runs (the security skill)
- [ ] <project>-core: the plan's products, tested (packages.md#the-projects-core-package)
- [ ] <project>-protos: a target per contract (packages.md#the-contracts-package)
- [ ] The delivery skill's Set up CI/CD for each, and tag its first release
- [ ] The delivery skill's Verify
```

### Add a service

A new service.

```
- [ ] Before designing, search online for its standard, then an implementation to adopt; invent nothing (system.md#building-the-established-way)
- [ ] <project>-protos: XProtos with XService, and XInternalService if processes call in, released and tagged before the service depends on it (the grpc skill's contracts in the protos package)
- [ ] Package <project>-x from packages.md#packageswift-template, with only the targets the plan names
- [ ] XCore: models, errors, repositories, ports (models.md), a use case per RPC (use-cases.md)
- [ ] XPostgres: each role's privileges, tables, row-level security, statements, a scope per role (the persistence skill)
- [ ] XGRPC: proto services over the use cases, conversions, clients for ports (the grpc skill)
- [ ] XCore's Workflows/ (the temporal skill), XValkey (the persistence skill), XKafka (the events skill), X<Provider> behind its port (models.md#ports), as the plan needs
- [ ] X: commands, Migrations over XPostgres' lists, Migrate, Serve with grpc.health.v1, BuildIndexes, and Run with a worker (the executable skill); its defaults and readers (the configuration skill); logging, tracing and health (the observability skill); its processes' certificates (the security skill's mutual TLS)
- [ ] Gateway, once built: routes for the public RPCs (the hummingbird skill)
- [ ] A test target per module the testing skill lists, over mocks, a file per tested type
- [ ] The delivery skill's Set up CI/CD, as a service
- [ ] The delivery skill's Verify
```

### Add an operation

An RPC, endpoint or use case.

```
- [ ] Before designing, search online for its standard, then an implementation to adopt; invent nothing (system.md#building-the-established-way)
- [ ] Contract: the RPC under its audience in XService, or in XInternalService (the grpc skill)
- [ ] <project>-protos released and tagged; the service and the gateway raise their requirement (packages.md#the-projects-core-package)
- [ ] XCore: the use case's files; its scope lists only what it touches (use-cases.md); its transaction (transactions.md); an event it records (the events skill's outbox)
- [ ] A workflow run it affects, reached from the use case (the temporal skill's reaching a run)
- [ ] XPostgres: the scopes of the roles it may run as adopt its scope protocol; its statements, and any migration or index (the persistence skill)
- [ ] XGRPC: the handler and the input's conversion, every error case mapped (the grpc skill)
- [ ] Executable: the use case on its role's database, passed to the service (the executable skill's composition root); a new setting (the configuration skill)
- [ ] Gateway, if public, with the hummingbird skill: openapi.yaml first, then the route in its tier; it deploys after the service (the grpc skill's contracts in the protos package)
- [ ] Tests: the use case's outcomes and the handler's statuses, over mocks (the testing skill)
- [ ] The delivery skill's Verify
```

### Review a backend

Reviewing a backend's architecture.

```
- [ ] Load the code-style, executable, persistence, grpc, security, testing and delivery skills, and temporal, events, hummingbird or authentication for each one the backend has, since each finding rests on its own skill's rules
- [ ] scripts/check_boundaries.sh from each service's and the gateway's root, and the code-style skill's Review code style
- [ ] Each use case: its files, its authorization and the right database role (use-cases.md)
- [ ] Each adapter only converts and delegates; every error case is mapped (the persistence and grpc skills)
- [ ] Each root: configuration read only there, every component in the ServiceGroup in dependency order (the executable skill)
- [ ] Workflows (the temporal skill) and tests (the testing skill)
- [ ] Swift settings, each target listing every module it imports (packages.md#packageswift-template), naming (conventions.md)
- [ ] Security (the security and authentication skills), performance and correctness; hand-rolled schemes (system.md#building-the-established-way)
- [ ] Findings ranked blocking (tenant isolation, authorization, credentials, the build), major (shapes), minor (naming, layout, logging), each with a file and line or an empty grep, the rule and the fix; change code only when asked
- [ ] The delivery skill's swift_ci.sh build and test; report each result, or why it couldn't run
- [ ] The report names each skill from the first line that wasn't loaded, and why
```
