---
name: architecture
description: Architects and checks Swift server backends. Use when planning a Swift backend or splitting it into services, adding a service, endpoint, use case, repository or webhook, drawing a Swift server's module boundaries or writing its Package.swift, wiring configuration, graceful shutdown, mTLS or JWT auth, naming server types and targets, or reviewing a Swift server's architecture. Builds them as gRPC microservices behind a Hummingbird gateway, one Swift package per service, with Postgres row-level security, Valkey and Temporal. Not for iOS, macOS or SwiftUI apps. Applies even when the user doesn't name the architecture.
---

# Architecture

## Purpose

Decides how a Swift backend splits into services and modules, who owns what and the shapes that hold a service together. A backend built another way, such as a Vapor app or a monolith, keeps its framework, transports and module layout: it takes only Core's shapes and the **code-style** skill's style, and gRPC, the gateway, Temporal or Kafka only when the user asks to adopt this architecture.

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
Worker ── TLS ──► Kafka
```

## A service's package

```
<project>-x
├── XCore         models, errors, repository protocols and commands, ports, use cases, workflows, activity containers
├── XPostgres     a scope per database role, repositories, statements, migrations
├── XGRPC         XService and XInternalService, Protobuf conversions, gRPC clients for Core's ports
├── XValkey       repositories for short-lived values
├── XKafka        event handlers and publishers
├── X<Provider>   a third-party API behind a Core port (LoansResend)
└── X             executable: commands, configuration defaults, migrations, composition roots
```

A service has only the targets it needs, each importing only what [its row](references/packages.md#the-targets-of-a-service) lists. Hard rules:
- XCore imports no driver, transport, contract, configuration or lifecycle module, so use cases test over mocks and a driver change touches one adapter ([Core's links](references/packages.md#what-core-may-link)).
- XCore imports Temporal only in `Workflows/` and the use cases that reach a workflow, and never builds its client or worker, so the rest of Core stays free of it.
- Adapter targets never import each other or Temporal, so each swaps or tests alone; the executable hands one to another through Core's protocols.
- Generated contract types never leave XGRPC, XKafka, the gateway's HTTP target and executables, so a contract change touches only conversions.
- Only an executable reads configuration, builds clients and runs the `ServiceGroup`, so wiring lives in one place and the code below it takes typed values.
- No service reads another's database; data crosses services only through contracts, so each owner changes its schema alone.

## Who owns what

| Concern | Owner |
|---|---|
| Business rules, authorization decisions, what an error means | The use case, in XCore; adapters only convert and delegate |
| What a service knows about another's data | A model in an XCore folder named for the owning service (`LoansCore/Catalog/`), never in `Ports/` |
| Protobuf ↔ domain, HTTP ↔ protobuf | `Protobuf/` in XGRPC and XKafka; the gateway's `Schemas/` |
| Messages between processes; the public API | `<project>-protos`; the gateway's OpenAPI document |
| Who the caller is | The token, verified by the gateway and again by each service |
| Which processes may call an internal RPC | The plan's callers per RPC, admitted by their certificates' DNS names through `InternalCallerInterceptor`; never the gateway |
| Tenant isolation | Row-level security; `<Project>Persistence` binds the caller per transaction, and each audience's use cases run as its database role (the **persistence** skill) |
| Durable, delayed or multi-service work | A Temporal workflow in XCore's `Workflows/` |
| Facts other services react to | An event (the **events** skill) |
| What every service needs identically | `<project>-core`: identity, tenant binding, transport readers, `<Project>Events` |

## Code style

Every Swift file follows the **code-style** skill. Load it before writing or reviewing Swift; this skill doesn't restate it.

## Troubleshooting

- A component left out of the `ServiceGroup` never runs: a `GRPCClient` or `PostgresClient` never connects, and its calls hang to their deadline.
- A token whose `kid` a verifier's key file lacks fails there as `unauthenticated`, so a new key reaches every verifier before Identity signs with it ([signing keys](references/security.md#signing-keys)).

## Prerequisites

- A Swift toolchain at the package's `swift-tools-version`.
- The sibling skills **code-style**, which every Swift file follows; **persistence**, for Postgres and Valkey; **grpc**, for contracts and handlers; **events**, for Kafka; **temporal**, for workflows; **hummingbird**, for the gateway; **testing**, for test targets and mocks; and **delivery**, for each package's CI, releases and deploys.

## Available Scripts

Each is in this skill's `scripts/`, runs from the package's root and exits non-zero on failure:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/swift_ci.sh` | `swift build` or `swift test` with the flags CI applies | `[--library] <build\|test> [arguments…]` |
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
| [use-cases.md](references/use-cases.md) | A model, error, repository, port or use case; transactions and authorization |
| [composition.md](references/composition.md) | A command, composition root, configuration and its readers, logging, observability, health or the ServiceGroup |
| [security.md](references/security.md) | mTLS, Postgres logins, tokens and their key files, secrets or webhooks |
| [conventions.md](references/conventions.md) | Naming anything or placing a file |

## Instructions

Copy the task's checklist below into the response, with Verify's lines in place of its final `Verify` item, and tick each item as it's done. A line naming a sibling skill, such as **code-style** or **delivery**, loads it there; Add a durable process is the **temporal** skill's checklist, Add an event the **events** skill's, and Add the gateway the **hummingbird** skill's. A new backend runs Plan a backend, then each Build order line's checklist ([the plan](references/system.md#the-plan)); with no task, propose the next unticked line. The `.md` files a checklist names are in `references/`.

### Verify

Last, in every task that changes code; a review runs its build and tests.

```
- [ ] scripts/swift_ci.sh build and test with POSTGRES_* and VALKEY_* set (the delivery skill's tests); report any suite that can't run
- [ ] scripts/check_boundaries.sh (packages.md#checking-the-boundaries), and the code-style skill's Verify
- [ ] Fix and repeat until all pass; a concurrency diagnostic is never silenced
- [ ] A check that couldn't run here, such as a missing toolchain, Postgres or swift-format, stays unticked, and the response says why
```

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
- [ ] The plan's answers on certificate authorities, Postgres, Temporal and local runs
- [ ] <project>-core: the plan's products, tested (packages.md#the-projects-core-package)
- [ ] <project>-protos: a target per contract (packages.md#the-contracts-package)
- [ ] The delivery skill's Set up CI/CD for each, and tag its first release; the code-style skill's Verify
```

### Add a service

A new service.

```
- [ ] When the feature has a standard or an open choice, search online (system.md#building-the-established-way), then design it
- [ ] <project>-protos: XProtos with XService, and XInternalService if processes call in, released and tagged before the service depends on it
- [ ] Package <project>-x from packages.md#packageswift-template, with only the targets the plan names
- [ ] XCore: models, errors, repositories, ports, a use case per RPC (use-cases.md)
- [ ] XPostgres: roles, tables, row-level security, statements, a scope per role (the persistence skill)
- [ ] XGRPC: proto services over the use cases, conversions, clients for ports (the grpc skill)
- [ ] XCore's Workflows/ (the temporal skill), XValkey (the persistence skill), XKafka (the events skill), X<Provider> as the plan needs
- [ ] X: commands, InMemoryProvider defaults, Migrations over XPostgres' lists, Migrate, Serve with grpc.health.v1, BuildIndexes, and Run with a worker (composition.md)
- [ ] Gateway, once built: routes for the public RPCs (the hummingbird skill)
- [ ] A test target per module the testing skill lists, over mocks, a file per tested type
- [ ] The delivery skill's Set up CI/CD, as a service
- [ ] Verify
```

### Add an operation

An RPC, endpoint or use case.

```
- [ ] When the feature has a standard or an open choice, search online (system.md#building-the-established-way), then design it
- [ ] Contract: the RPC under its audience in XService, or in XInternalService
- [ ] <project>-protos released and tagged; the service and the gateway raise their requirement (packages.md#the-projects-core-package)
- [ ] XCore: the use case's files; its scope lists only what it touches (use-cases.md); an event it records (the events skill's outbox)
- [ ] A workflow run it affects, reached from the use case (the temporal skill's reaching a run)
- [ ] XPostgres: the scopes of the roles it may run as adopt its scope protocol
- [ ] XGRPC: the handler and the input's conversion, every error case mapped
- [ ] Executable: the use case on its role's database, passed to the service
- [ ] Gateway, if public, with the hummingbird skill: openapi.yaml first, then the route in its tier; it deploys after the service (the grpc skill's contracts in the protos package)
- [ ] Tests: the use case's outcomes and the handler's statuses, over mocks
- [ ] Verify
```

### Prepare for production

Before the first production deploy.

```
- [ ] Each role's pool and timeouts, within Postgres's max_connections (the persistence skill's connections and timeouts)
- [ ] Each root: grpc.health.v1, observability, secrets from files, the worker's shutdown period (composition.md)
- [ ] The plan's Operations, answered by the user (system.md#the-plan)
- [ ] Verify
```

### Review a backend

Reviewing a backend's architecture.

```
- [ ] scripts/check_boundaries.sh from each service's and the gateway's root, and the code-style skill's Review of code style
- [ ] Each use case: its files and the right database role
- [ ] Each adapter only converts and delegates; every error case is mapped
- [ ] Each root: configuration read only there, every component in the ServiceGroup in dependency order
- [ ] Workflows (the temporal skill) and tests (the testing skill)
- [ ] Swift settings, each target listing every module it imports (packages.md#packageswift-template), naming (conventions.md)
- [ ] Security, performance and correctness; hand-rolled schemes (system.md#building-the-established-way)
- [ ] Findings ranked blocking (tenant isolation, authorization, credentials, the build), major (shapes), minor (naming, layout, logging), each with a file and line or an empty grep, the rule and the fix; change code only when asked
- [ ] scripts/swift_ci.sh build and test; report each result, or why it couldn't run
```
