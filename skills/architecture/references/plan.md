# Planning

Finding each choice's established solution, and the plan written before any code.

## Building the established way

Before designing a feature, a scheme or a format the skills don't settle, such as payments, webhooks or file uploads, search online for how it's already solved, in this order:

1. The standard: an RFC, OWASP's guidance, or the provider's or library's own documentation. Where none covers it, the pattern production systems share.
2. A maintained Swift library that implements it, or a snippet to copy.
3. A solution in another language to port.

- What is adopted, copied or ported is checked against the standard and fixed where it departs. Only what nothing covers is written from scratch, in native Swift.
- It lands in the shape it belongs in: a model, a use case, a port's adapter or a workflow.
- An operation the skills' shapes settle, such as a list or a state change, needs no search.

## The plan

`PLAN.md` at the root of the repository. Each Build order line is ticked once its checklist is done, and a departure joins Decisions in the change that makes it.

```markdown
# <Project>

## Modules
| Module | Owns | Tables (a user's rows?) | Workflows | Adapters |
|---|---|---|---|---|

## Use cases
| Use case | Module | Acts for | Called by: a route, a module or a process |
|---|---|---|---|

## Processes that span modules
| Process | Started by | Steps, in order, each with the module it writes |
|---|---|---|

## Routes
| Route | Who may reach it | Use case |
|---|---|---|

## Decisions
- Each boundary and why it holds
- Each open choice's pick, its reason and its sources; each departure from a default

## Operations
- The platform of each environment and its servers' architecture, the image registry, the CI host
- Postgres: where it runs, its TLS mode, its backups
- Temporal: its address, its namespace per environment, how a process proves itself

## Build order
1. [ ] The package and the executable: Start a project
2. [ ] Users, then Identity: Add a module
3. [ ] Each other module, after the ones it calls, a line each: Add a module
4. [ ] Each process that spans modules: Add a workflow
5. [ ] Production: Prepare for production

## Questions
- Each question for the user, with the answer the plan assumes
```

Operations holds the user's answers, with no default. Setting up servers, networks, the edge proxy, certificate issuance, backups and telemetry backends is outside these skills, as are client SDKs and frontends.
