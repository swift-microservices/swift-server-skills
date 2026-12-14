# Swift Server Skills

[![Validate](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Agent skills](https://agentskills.io) that teach Claude and Codex to design, build, review and ship Swift server backends as modular monoliths: one package, one executable, and a module per area of the business. They ship as one plugin, `swift-server-skills`, and each skill owns one topic.

## The shape they teach

- **Each module has a public API of use case protocols.** `LoansCore` holds the protocols, their inputs and errors, and the models callers see. `Loans` implements them, and `LoansPostgres` stores the data. The gateway and other modules see only `LoansCore`.
- **Each module owns its data**, in a Postgres schema of its own, under row-level security.
- **Processes that write into several modules live in a layer above them.** `Workflows` holds them as Temporal workflows, each step calling one module's use case.
- **One executable** runs `serve`, `worker run` and `migrate`, and is the only code that reads configuration.

The stack is Hummingbird, Postgres, Temporal and, where a cache is needed, Valkey.

## Skills

| Skill | Decides |
|---|---|
| `architecture` | Modules and their targets, how they work together, the plan, `Package.swift`, use cases, models, repositories' protocols and ports, the backend's own `CLAUDE.md` and rules |
| `code-style` | How the Swift reads: naming values before a call, typed errors, concurrency, imports, documentation, formatting |
| `persistence` | Postgres roles, row-level security, statements, repositories, migrations and indexes; Valkey for caches and counters |
| `temporal` | Workflows, activities, starting and reaching a run, changing a workflow, the worker and schedules |
| `hummingbird` | The HTTP API: the OpenAPI document, contexts by audience, controllers, conversions, errors and versions |
| `executable` | The commands, each composition root's sections, the `ServiceGroup` and shutdown |
| `configuration` | Settings, defaults, keys and readers |
| `observability` | Logs, metrics, traces and health |
| `testing` | What each target's tests prove and over what, stubs and fixtures |
| `security` | What each connection proves, certificates, and which process holds which secret |
| `delivery` | Verify, CI, the image, deployments and preparing for production |
| `authentication` | Sign-in, sessions, tokens, passwords, and authorization in layers |

In Claude Code each is `/swift-server-skills:<skill>`.

## How they work together

Each rule has one home. Where a task reaches another skill's topic, the skill names it and the agent loads it then, so a task pays only for what it uses. A big task is a chain of small ones: adding a module runs the **persistence** skill's Change the schema, then the **hummingbird** skill's Add a route.

In Claude Code, three subagents keep a long task's context small, never more than four at once: a `builder` runs one step of a chain, `reviewer`s cover a review's four areas, and `researcher`s look up how open choices are already solved.

## Installation

**Claude Code**

```
/plugin marketplace add swift-microservices/swift-server-skills
/plugin install swift-server-skills@swift-server-skills
```

**Codex**

```bash
codex plugin marketplace add swift-microservices/swift-server-skills
```

Then open `/plugins` in Codex and install `swift-server-skills`.

## Repository layout

```
.claude-plugin/marketplace.json     the Claude Code marketplace, and the plugin's manifest
.codex-plugin/plugin.json           the Codex plugin
.agents/plugins/marketplace.json    the Codex marketplace
agents/                             Claude Code subagents: builder.md, reviewer.md, researcher.md
skills/                             each with SKILL.md and agents/openai.yaml
├── architecture/      references/ (modules.md, use-cases.md, models.md, package.md, plan.md, instructions.md), scripts/check_boundaries.sh
├── authentication/    references/ (tokens.md, credentials.md)
├── code-style/        references/ (style.md), scripts/check_style.sh
├── configuration/
├── delivery/          references/ (dokploy.md), scripts/swift_ci.sh
├── executable/        references/ (roots.md)
├── hummingbird/       references/ (api.md)
├── observability/
├── persistence/       references/ (postgres.md, valkey.md)
├── security/
├── temporal/          references/ (workflows.md, activities.md, worker.md)
└── testing/
evals/                              the plugin's behavioural suite, for `claude plugin eval`
CLAUDE.md                           the rules for changing the skills
```

## License

MIT. See [LICENSE](LICENSE).
