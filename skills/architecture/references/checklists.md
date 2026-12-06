# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it. A line on a package, a process or where data lives reads the plan's architecture's reference first, [microservices.md](microservices.md) or [monolith.md](monolith.md). In a modular monolith a line on a service is its module's, and a line on a package, an executable, CI or a deploy applies once, to the one package ([the plan](monolith.md#the-plan)). With direct calls, a line that runs the grpc skill's Change a contract instead adds the operation to the module's `XInternalService` and its callers' `XClients`, where another module calls it ([how modules talk](monolith.md#how-modules-talk)).

## Plan a backend

```
- [ ] Requirements, scale and trade-offs; each open choice searched online (system.md#building-the-established-way)
- [ ] Microservices or a modular monolith: recommend one from the project's facts and ask; for a monolith, how modules talk and where their data lives too (monolith.md#choosing-the-architecture)
- [ ] The capabilities and the data each owns; a service or a module per capability (system.md#splitting-a-system-into-services)
- [ ] Name each service, its target names clashing with no target in the graph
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
- [ ] Run the delivery skill's Set up CI/CD for each, and tag its first release
- [ ] The delivery skill's Verify
```

## Add a service

```
- [ ] Before designing, search online for its standard, then an implementation to adopt; invent nothing (system.md#building-the-established-way)
- [ ] Package <project>-x from packages.md#packageswift-template, with only the targets the plan names
- [ ] XCore: models, errors, repositories, ports (models.md), a use case per RPC (use-cases.md)
- [ ] Run the persistence skill's Change the schema: XPostgres, and XValkey if the plan names short-lived state
- [ ] Run the grpc skill's Change a contract: XProtos with XService, and XInternalService if processes call in; then XGRPC
- [ ] Run the temporal skill's Add a durable process for each workflow the plan names
- [ ] Run the events skill's Add an event for each event the service publishes or consumes
- [ ] X<Provider> behind its port (models.md#ports), as the plan needs
- [ ] Run the executable skill's Add the executable
- [ ] Run the hummingbird skill's Add a route for each public RPC, once the gateway is built
- [ ] Run the testing skill's Add tests for each target
- [ ] Run the delivery skill's Set up CI/CD, as a service
- [ ] The delivery skill's Verify
```

## Add an operation

```
- [ ] Before designing, search online for its standard, then an implementation to adopt; invent nothing (system.md#building-the-established-way)
- [ ] XCore: the use case's files; its scope lists only what it touches (use-cases.md); its transaction (transactions.md); an event it records (the events skill's outbox)
- [ ] A workflow run it affects, reached from the use case (the temporal skill's reaching a run)
- [ ] Run the persistence skill's Change the schema: the scopes of the roles it may run as, its statements, and any migration or index
- [ ] Run the grpc skill's Change a contract: the RPC under its audience in XService, or in XInternalService, then its handler
- [ ] Executable: the use case on its role's database, passed to the service (the executable skill's composition root)
- [ ] Run the configuration skill's Add a setting for each new setting
- [ ] Run the hummingbird skill's Add a route, if the RPC is public
- [ ] Run the testing skill's Add tests: the use case's outcomes and the handler's statuses
- [ ] The delivery skill's Verify
```

## Review a backend

```
- [ ] scripts/check_boundaries.sh from each service's and the gateway's root, or a monolith's
- [ ] Run the code-style skill's Review code style
- [ ] Each use case: its files, its authorization and the right database role (use-cases.md)
- [ ] Each adapter only converts and delegates; every error case is mapped (the persistence and grpc skills)
- [ ] Each root: configuration read only there, every component in the ServiceGroup in dependency order (the executable skill)
- [ ] Workflows (the temporal skill), events (the events skill) and the gateway (the hummingbird skill), for each one the backend has
- [ ] Tests (the testing skill)
- [ ] Swift settings, each target listing every target and product it imports (packages.md#packageswift-template), naming (conventions.md)
- [ ] What each hop proves (the security skill); performance and correctness; hand-rolled schemes (system.md#building-the-established-way)
- [ ] Run the authentication skill's Review authentication, if the backend issues or verifies tokens
- [ ] Findings ranked blocking (tenant isolation, authorization, credentials, the build), major (shapes), minor (naming, layout, logging); every finding at every rank is its own bullet with a file and line or an empty grep, the rule and its skill, and the fix, each kept whole from its reviewer's report; change code only when asked
- [ ] The delivery skill's swift_ci.sh build and test; report each result, or why it couldn't run
- [ ] Each line's skills loaded, whatever the package's size; the report names any that couldn't be loaded, and why
```
