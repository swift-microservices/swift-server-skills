# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Plan a backend

```
- [ ] Requirements, scale and trade-offs; each open choice searched online (system.md#building-the-established-way)
- [ ] The capabilities and the data each owns; a service per capability (system.md#splitting-a-system-into-services)
- [ ] Name each service, its target names clashing with no module in the graph
- [ ] Per service: XService RPCs by audience, XInternalService RPCs and callers with no call cycle, tables (tenant or not), workflows, events, short-lived state
- [ ] Per service: its targets and commands; its own Postgres and roles, if it stores data (system.md#data-placement)
- [ ] <project>-core's products, <project>-protos' contracts, the gateway's routes by tier
- [ ] Write the plan from system.md#the-plan; check it against the hard rules and put its questions, with Postgres's, Temporal's and the platform's setup, to the user before any code
```

## Start a project

```
- [ ] The plan's answers on certificate authorities, Postgres, Temporal and local runs (the security skill)
- [ ] <project>-core: the plan's products, tested (packages.md#the-projects-core-package)
- [ ] <project>-protos: a target per contract (packages.md#the-contracts-package)
- [ ] The delivery skill's Set up CI/CD for each, and tag its first release
- [ ] The delivery skill's Verify
```

## Add a service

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

## Add an operation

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

## Review a backend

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
