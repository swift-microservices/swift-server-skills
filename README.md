# Swift Server Skills

[![Validate](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Agent skills](https://agentskills.io) that teach Claude and Codex to design, build, review and ship Swift server backends: gRPC microservices or a modular monolith, behind a Hummingbird gateway, with Postgres row-level security, Valkey and Temporal. They ship as one plugin, `swift-server-skills`, and each skill owns one topic.

## Skills

| Skill | In Claude Code | Decides |
|---|---|---|
| `architecture` | `/swift-server-skills:architecture` | Microservices or a modular monolith, how a backend splits into services or modules, the plan, each package's targets and what they may import, who owns what, names and folders, and Core: domain models, errors, repositories and commands, ports, use cases, transactions and authorization |
| `code-style` | `/swift-server-skills:code-style` | How the Swift reads: errors and typed throws, building values before a call, concurrency, access control and imports, Foundation, documentation comments, formatting |
| `persistence` | `/swift-server-skills:persistence` | Postgres and Valkey: database roles, row-level security and tenants, repositories and statements, pages, pools, migrations and short-lived values |
| `grpc` | `/swift-server-skills:grpc` | Contracts in the protos package, the services a service implements, handlers and conversions, pages, status codes, interceptors, clients and transports |
| `events` | `/swift-server-skills:events` | Facts on a topic, through swift-events over Kafka or Valkey: choosing an event over a call or a workflow, its contract, the outbox, consumers, the driver and the worker |
| `temporal` | `/swift-server-skills:temporal` | Durable work: workflows, activities, starting and reaching runs, changing a workflow, schedules and the worker |
| `hummingbird` | `/swift-server-skills:hummingbird` | The public HTTP API on Hummingbird: the gateway's OpenAPI document, request contexts and tiers, controllers, errors and versions |
| `executable` | `/swift-server-skills:executable` | The executable: its commands, each composition root's sections, the `ServiceGroup` and graceful shutdown |
| `configuration` | `/swift-server-skills:configuration` | swift-configuration: providers, the defaults a deployment overrides, readers and keys |
| `observability` | `/swift-server-skills:observability` | Logging, metrics and traces across every hop, and health checks |
| `testing` | `/swift-server-skills:testing` | A test target beside each target, what each proves and over what, and hand-written mocks |
| `security` | `/swift-server-skills:security` | What each hop between processes proves: the trust model, mutual TLS, certificates and their reloading, secrets as files |
| `delivery` | `/swift-server-skills:delivery` | Verify, package kinds, the gate, CI workflows, releases, images, the deployment contract, each platform's deploy, and preparing for production |
| `authentication` | `/swift-server-skills:authentication` | Users: accounts, sessions, tokens and their signing keys, passwords, attempt limits, authorization in layers, the JWK Set |

## How they work together

Each skill owns its topic, and each rule has one home in one skill. Where a task reaches a sibling's topic, the skill names that sibling, such as "every Swift file follows the **code-style** skill", and the agent loads it. Every skill also installs and works on its own.

A big task is a chain of small ones: adding a service runs the **persistence** skill's Change the schema, then the **grpc** skill's Change a contract, and so on, and each step loads only the few skills it needs. In Claude Code, the plugin's `builder` subagent runs each step in a fresh context and a `reviewer` checks it before the next, `reviewer`s review a backend's areas at once, and `researcher`s search for how each open choice is already solved, so a long task keeps its skills whole when the conversation is compacted.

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
agents/                             Claude Code subagents: builder.md runs a checklist's step, reviewer.md reviews
                                    a step or one area, researcher.md searches for how an open choice is solved
skills/
├── architecture/      SKILL.md, agents/openai.yaml, scripts/ (check_boundaries.sh, common.sh),
│                      references/ (system.md, microservices.md, monolith.md, packages.md, stack.md, conventions.md,
│                      use-cases.md, models.md, transactions.md, system-use-cases.md)
├── code-style/        SKILL.md, agents/openai.yaml, scripts/ (check_style.sh, common.sh), references/ (style.md)
├── persistence/       SKILL.md, agents/openai.yaml, references/ (postgres.md, valkey.md, transport.md)
├── grpc/              SKILL.md, agents/openai.yaml, references/ (contracts.md, handlers.md, transport.md)
├── events/            SKILL.md, agents/openai.yaml, references/ (contract.md, outbox.md, consumers.md, transport.md)
├── temporal/          SKILL.md, agents/openai.yaml, references/ (workflows.md, activities.md, transport.md)
├── hummingbird/       SKILL.md, agents/openai.yaml, references/ (gateway.md, transport.md, monolith.md)
├── executable/        SKILL.md, agents/openai.yaml, references/ (roots.md, monolith.md)
├── configuration/     SKILL.md, agents/openai.yaml, references/ (readers.md)
├── observability/     SKILL.md, agents/openai.yaml, references/
├── testing/           SKILL.md, agents/openai.yaml, references/ (test-targets.md)
├── security/          SKILL.md, agents/openai.yaml, references/ (mutual-tls.md)
├── delivery/          SKILL.md, agents/openai.yaml, scripts/ (swift_ci.sh), references/ (dokploy.md)
└── authentication/    SKILL.md, agents/openai.yaml, references/ (tokens.md, sessions.md, credentials.md)
                       every skill's references/ also holds checklists.md, its tasks' checklists
evals/                              end-to-end cases in the layout `claude plugin eval` reads
CLAUDE.md                           the rules for changing the skills
```

## License

MIT. See [LICENSE](LICENSE).
