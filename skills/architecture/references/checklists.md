# Checklists

Each task's checklist, which the agent copies into its response as [the instructions](../SKILL.md#instructions) give. The `.md` files a checklist names are references beside this one, and its scripts are in the skill's `scripts/`.

## Contents
- Verify
- Plan a backend
- Start a project
- Add a service
- Add an operation
- Add a durable process
- Add an event
- Add the gateway
- Prepare for production
- Review a backend

## Verify

```
- [ ] scripts/swift_ci.sh build and test with POSTGRES_* and VALKEY_* set (the delivery skill's tests); report any suite that can't run
- [ ] scripts/check_boundaries.sh (packages.md#checking-the-boundaries), and the code-style skill's Verify
- [ ] Fix and repeat until all pass; a concurrency diagnostic is never silenced
- [ ] A check that couldn't run here, such as a missing toolchain, Postgres or swift-format, stays unticked, and the response says why
```

## Plan a backend

```
- [ ] Requirements, scale and trade-offs; each open choice searched online (the code-style skill's building the established way)
- [ ] The capabilities and the data each owns; a service per capability (system.md#splitting-a-system-into-services)
- [ ] Name each service, its target names clashing with no module in the graph
- [ ] Per service: XService RPCs by audience, XInternalService RPCs and callers with no call cycle, tables (tenant or not), workflows, events, short-lived state
- [ ] Per service: its targets and commands; its own Postgres and roles, if it stores data (system.md#data-placement)
- [ ] <project>-core's products, <project>-protos' contracts, the gateway's routes by tier
- [ ] Write the plan from system.md#the-plan; check it against the hard rules and put its questions, with Postgres's, Temporal's and the platform's setup, to the user before any code
```

## Start a project

```
- [ ] The plan's answers on certificate authorities, Postgres, Temporal and local runs
- [ ] <project>-core: the plan's products, tested (packages.md#the-projects-core-package)
- [ ] <project>-protos: a target per contract (packages.md#the-contracts-package)
- [ ] The delivery skill's Set up CI/CD for each, and tag its first release; the code-style skill's Verify
```

## Add a service

```
- [ ] When the feature has a standard or an open choice, search online (the code-style skill's building the established way), then design it
- [ ] <project>-protos: XProtos with XService, and XInternalService if processes call in, released and tagged before the service depends on it
- [ ] Package <project>-x from packages.md#packageswift-template, with only the targets the plan names
- [ ] XCore: models, errors, repositories, ports, a use case per RPC (use-cases.md)
- [ ] XPostgres: roles, tables, row-level security, statements, a scope per role (persistence.md)
- [ ] XGRPC: proto services over the use cases, conversions, clients for ports (grpc.md)
- [ ] XCore's Workflows/, XValkey, XKafka, X<Provider> as the plan needs
- [ ] X: commands, InMemoryProvider defaults, Migrations over XPostgres' lists, Migrate, Serve with grpc.health.v1, BuildIndexes, and Run with a worker (composition.md)
- [ ] Gateway, once built: routes for the public RPCs (gateway.md)
- [ ] A test target per module testing.md lists, over mocks, a file per tested type
- [ ] The delivery skill's Set up CI/CD, as a service
- [ ] Verify
```

## Add an operation

```
- [ ] When the feature has a standard or an open choice, search online (the code-style skill's building the established way), then design it
- [ ] Contract: the RPC under its audience in XService, or in XInternalService
- [ ] <project>-protos released and tagged; the service and the gateway raise their requirement (packages.md#the-projects-core-package)
- [ ] XCore: the use case's files; its scope lists only what it touches (use-cases.md); an event it records (events.md#the-outbox)
- [ ] A workflow run it affects, reached from the use case (workflows.md#reaching-a-run-from-a-use-case)
- [ ] XPostgres: the scopes of the roles it may run as adopt its scope protocol
- [ ] XGRPC: the handler and the input's conversion, every error case mapped
- [ ] Executable: the use case on its role's database, passed to the service
- [ ] Gateway, if public: openapi.yaml first, then the route in its tier; it deploys after the service (grpc.md#contracts-in-the-protos-package)
- [ ] Tests: the use case's outcomes and the handler's statuses, over mocks
- [ ] Verify
```

## Add a durable process

```
- [ ] When the feature has a standard or an open choice, search online (the code-style skill's building the established way), then design it
- [ ] Design the workflow: waiting, handlers, compensation, versioning (workflows.md#changing-a-workflow)
- [ ] Each person's change: its use case writes it, then signals the run, or sends an update if only the run decides (workflows.md#reaching-a-run-from-a-use-case)
- [ ] XCore: the system use cases its activities run, adopted by the worker scope (use-cases.md#system-use-cases)
- [ ] XCore/Workflows/<WorkflowName>/: the workflow, its activity container over use case and port protocols, named ActivityOptions (workflows.md)
- [ ] The use case that starts it, holding TemporalClient and the task queue, after its transaction commits, by a deterministic id
- [ ] Executable: TemporalClient and the task queue into Serve's use cases; the worker group and its Run root
- [ ] Tests: the workflow and the starting use case on the test server, its activities over mocks
- [ ] Verify
```

## Add an event

```
- [ ] An event, not a workflow or RPC (events.md#choosing-a-mechanism), in the plan's Events
- [ ] Publisher: its contract, outbox and relay (events.md#the-outbox)
- [ ] Each consumer: a system use case safe to run twice, its handler (events.md#consumers)
- [ ] Worker roots (events.md#the-worker); tests over mocks
- [ ] Verify
```

## Add the gateway

```
- [ ] Package <project>-gateway (packages.md#the-gateway-package)
- [ ] GatewayHTTP: openapi.yaml first, then each route's tier, controller, conversions and errors (gateway.md)
- [ ] Gateway: its command and Serve root (composition.md#the-gateways-root)
- [ ] GatewayHTTPTests over mocks
- [ ] The delivery skill's Set up CI/CD, as a service
- [ ] Verify
```

## Prepare for production

```
- [ ] Each role's pool and timeouts, within Postgres's max_connections (persistence.md#connections-and-timeouts)
- [ ] Each root: grpc.health.v1, observability, secrets from files, the worker's shutdown period (composition.md)
- [ ] The plan's Operations, answered by the user (system.md#the-plan)
- [ ] Verify
```

## Review a backend

```
- [ ] scripts/check_boundaries.sh from each service's and the gateway's root, and the code-style skill's Review of code style
- [ ] Each use case: its files and the right database role
- [ ] Each adapter only converts and delegates; every error case is mapped
- [ ] Each root: configuration read only there, every component in the ServiceGroup in dependency order
- [ ] Workflows (workflows.md) and tests (testing.md)
- [ ] Swift settings, each target listing every module it imports (packages.md#packageswift-template), naming (conventions.md)
- [ ] Security, performance and correctness
- [ ] Findings ranked blocking (tenant isolation, authorization, credentials, the build), major (shapes), minor (naming, layout, logging), each with a file and line or an empty grep, the rule and the fix; change code only when asked
- [ ] scripts/swift_ci.sh build and test; report each result, or why it couldn't run
```
