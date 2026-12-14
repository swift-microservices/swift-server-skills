---
name: architecture
description: Architects modular-monolith Swift backends. Use when planning a Swift backend, splitting it into modules, adding a module or an operation, writing a use case, domain model, error, repository or port, orchestrating a process that writes into several modules, laying out targets or writing its Package.swift, placing and naming files, writing the backend's CLAUDE.md or rules, or reviewing a Swift server's architecture. Builds on Hummingbird, Postgres and Temporal in one Swift package, with use case protocols as each module's public API. Not for iOS, macOS or SwiftUI apps. Applies even when the user doesn't name the architecture.
---

# Architecture

A Swift backend is a modular monolith: one package, one executable and one image, with each area of the business in a module that owns its data. A module's use case protocols are its public API. A process that writes into several modules lives in `Workflows`, the layer above them.

## Instructions

- Copy the task's [checklist](#checklists) into the response, tick each item as it's done, and end with it. With no task, propose the plan's next unticked line.
- Load the **code-style** skill before writing Swift, and each other skill a line names as that line starts.
- A line that runs another skill's checklist copies it in under itself and leaves its Verify to the last line.
- After the conversation is compacted, load this skill and the current line's skills again.
- In Claude Code, subagents keep a long task's context small, at most four at a time: a `swift-server-skills:researcher` per open choice, one `swift-server-skills:builder` at a time for a line that runs another skill's checklist, and a `swift-server-skills:reviewer` per area of a review. Without subagents, the session does the work itself.
- An existing backend built another way keeps its layout and takes the [use cases](references/use-cases.md) and [models](references/models.md), unless the user asks for the rest.

## The targets

`X` is a module (`Loans`), `<Project>` the project (`Bookshelf`):

| Target | Holds | Links |
|---|---|---|
| `XCore` | The module's public API: use case protocols, their inputs and errors, the models callers see | `<Project>Core` |
| `X` | Use cases, policies, ports, repository protocols, commands, the module's workflows | Any `XCore`, Persistence, Temporal |
| `XPostgres` | Repositories, statements, migrations, the scope | Its `X`, `<Project>Postgres`, PostgresNIO |
| `X<Technology>` | One technology behind a port: `LoansResend`, `IdentityBcrypt` | The port's target, its SDK |
| `Workflows`, `WorkflowsCore` | Processes that write into several modules, and the use cases that start them | Any `XCore`, Temporal |
| `Gateway` | The HTTP API | Any `XCore`, Hummingbird |
| `<Project>Core`, `<Project>Postgres`, `<Project>JWT` | Value types and conversions several modules share | Libraries |
| `<Project>` | The executable: the commands and their configuration | Everything |

- A target sees another module only through its `XCore`. The executable alone links implementations and adapters, and hands each where its protocol is asked for.
- A module declares only the targets it needs. Its targets, folders and names are in [modules.md](references/modules.md).

## How modules work together

| Need | Mechanism |
|---|---|
| An answer from another module | Its reading use case (`FindUserByID`, `GetBook`), called through its `XCore` protocol, outside the caller's transaction |
| A write in the module's own tables | A use case, in one transaction |
| Work that waits, retries or must finish, writing one module's data | A workflow in that module |
| A process that writes into several modules | A workflow in `Workflows`, whose activities call each module's use cases |

- A module writes only its own schema, and its foreign keys, joins and views stay inside it. It holds another module's id as a plain column.
- An `XCore` links no other module's, so two modules may call each other's use cases with no cycle between targets.
- Rules stay in the module that owns the data; `Workflows` decides only the order of the steps. It holds no tables.

## Who owns what

| Concern | Owner |
|---|---|
| Business rules, authorization, what an error means | The use case, in `X` |
| Values that decide behaviour: lifetimes, limits, attempts | An `XPolicy` |
| Storing and reading rows | The repository, in `XPostgres` (the **persistence** skill) |
| HTTP to use case and back | `Gateway` (the **hummingbird** skill) |
| Durable, delayed or multi-module work | A workflow (the **temporal** skill) |
| Reading configuration, building clients, running the process | The executable (the **executable** skill) |

## Examples

Examples are Bookshelf's, a lending library:

| Module | Owns |
|---|---|
| `Users` | Accounts: a person's name, address and role |
| `Identity` | How a person proves who they are: passwords, sessions and the tokens a session issues |
| `Catalog` | Books |
| `Loans` | Who has borrowed what; `LoanWorkflow` marks a loan overdue and sends a notice |
| `Workflows` | Processes that span modules: `RegistrationWorkflow`, `AccountDeletionWorkflow` |

`BorrowBook` is a use case of `Loans`: it asks `Catalog` for the book through `GetBookUseCaseProtocol`, then creates the loan in its own transaction. `AccountDeletionWorkflow` deletes a user's credentials, loans and account, each through its module's use case. A user's plan, code and review use the user's own names.

## Checklists

### Plan a backend

```
- [ ] Requirements, and each open choice searched for its established solution (plan.md#building-the-established-way)
- [ ] The modules, the data each owns, and the processes that span them (modules.md#splitting-into-modules)
- [ ] Per module: its use cases by actor, its tables, its workflows, its adapters
- [ ] The routes, and the use case behind each
- [ ] Write PLAN.md from plan.md#the-plan, and put its questions to the user before any code
```

### Start a project

```
- [ ] The package: Package.swift and the shared targets (package.md)
- [ ] Run the executable skill's Add the executable
- [ ] Run the delivery skill's Set up CI/CD
- [ ] Run Write the project's instructions
- [ ] The delivery skill's Verify
```

### Add a module

```
- [ ] Its targets in Package.swift, each joining with its first file (package.md)
- [ ] XCore: models, and each use case's protocol, input and error (models.md, use-cases.md)
- [ ] X: the use cases, policies, ports and repository protocols (use-cases.md, models.md)
- [ ] Run the persistence skill's Change the schema
- [ ] Run the temporal skill's Add a workflow for each one the plan names
- [ ] X<Technology> for each port (models.md#ports)
- [ ] The executable: the module's part of each root (the executable skill)
- [ ] Run the hummingbird skill's Add a route for each public operation
- [ ] Run the testing skill's Add tests
- [ ] The module's rule, when it has business rules of its own (instructions.md#a-modules-rule)
- [ ] The delivery skill's Verify
```

### Add an operation

```
- [ ] Its actor, and so its subject, checks and role (use-cases.md#who-it-acts-for)
- [ ] XCore: the protocol, input and error; X: the use case and its scope (use-cases.md)
- [ ] A process that writes into several modules: run the temporal skill's Add a workflow, in Workflows
- [ ] Run the persistence skill's Change the schema, when it needs a statement, a column or an index
- [ ] Run the configuration skill's Add a setting for each new setting
- [ ] The executable: the use case, on its role's database (the executable skill)
- [ ] Run the hummingbird skill's Add a route, if it's public
- [ ] Run the testing skill's Add tests
- [ ] The delivery skill's Verify
```

### Write the project's instructions

For a new backend, or to cut an existing one's instructions down to what is its own.

```
- [ ] The plugin, installed for the project (instructions.md#installing-the-plugin)
- [ ] CLAUDE.md, with the user's answers on how they work (instructions.md#claudemd)
- [ ] A rule per module with business rules of its own, and for Workflows and Gateway (instructions.md#a-modules-rule)
- [ ] Each line checked: what a skill or the code states is deleted, and a departure from a skill says why (instructions.md#what-goes-where)
- [ ] Each command, path and type they name exists
```

### Review a backend

Each area goes to one reviewer, or to the session when there are none. Load the skills an area names before reading its code: their gotchas are what a review finds.

```
- [ ] Area: modules and use cases: scripts/check_boundaries.sh; targets, ownership, actors, errors, transactions (modules.md, use-cases.md, models.md); the code-style skill's Review code style
- [ ] Area: data: load the persistence skill; roles, row-level security, statements, migrations, indexes
- [ ] Area: processes: load the temporal, executable, configuration and observability skills; workflows, activities, the worker, roots, settings, telemetry
- [ ] Area: the edge: load the hummingbird, authentication, security and testing skills; routes, contexts, errors, sign-in, tokens, secrets, what the tests cover
- [ ] Findings: rank each blocking (isolation, authorization, credentials, the build), major (shapes) or minor (naming, layout, logging), with its file and line, the rule and the fix; change code only when asked
- [ ] The delivery skill's scripts/swift_ci.sh build and test, and their results
```

## Available Scripts

Run from the package's root; it exits non-zero on failure:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/check_boundaries.sh` | The boundaries `Package.swift` can't state | `<Project>`: `Bookshelf` |

## Gotchas

- `package` access reaches every target of the package, so a target's `dependencies` are the only wall between modules: adding another module's implementation there compiles and breaks the boundary.
- A call to another module, a provider's read or a slow hash inside `withTransaction` holds a pooled connection while it waits, and a slow one stalls every request.
- A rule over a count, such as a loan limit, lets two concurrent requests both pass unless the transaction first locks what it counts ([transactions](references/use-cases.md#transactions)).

## References

| Reference | Read when |
|---|---|
| [modules.md](references/modules.md) | Splitting into modules; a module's targets, folders and names; a process that spans modules |
| [use-cases.md](references/use-cases.md) | A use case: its files, body, actor, errors, transaction and logging |
| [models.md](references/models.md) | A model, a policy, a repository protocol and its commands, or a port |
| [package.md](references/package.md) | `Package.swift`, a target's dependencies, the stack and its versions |
| [plan.md](references/plan.md) | Planning a backend, or searching for an established solution |
| [instructions.md](references/instructions.md) | The backend's own `CLAUDE.md` and `.claude/rules/` |
