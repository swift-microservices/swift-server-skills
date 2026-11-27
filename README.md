# Swift Server Skills

[![Validate](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Agent skills](https://agentskills.io) that teach Claude and Codex to design, build, review and ship Swift server backends: gRPC microservices behind a Hummingbird gateway, or a modular monolith, with Postgres row-level security, Valkey and Temporal. They ship as one plugin, `swift-server-skills`, and each skill owns one topic.

## Skills

| Skill | In Claude Code | Decides |
|---|---|---|
| `architecture` | `/swift-server-skills:architecture` | How a backend splits into services, the targets of each, Core's shapes, the gRPC adapters, events, composition and configuration, security, Valkey, test targets, names and folders |
| `code-style` | `/swift-server-skills:code-style` | How the Swift reads: errors and typed throws, building values before a call, concurrency, access control and imports, Foundation, documentation comments, formatting |
| `persistence` | `/swift-server-skills:persistence` | Postgres: database roles, row-level security and tenants, repositories and statements, pages, pools and migrations |
| `temporal` | `/swift-server-skills:temporal` | Durable work: workflows, activities, starting and reaching runs, changing a workflow, schedules and the worker |
| `http-api` | `/swift-server-skills:http-api` | The public HTTP API: the gateway's OpenAPI document, request contexts and tiers, controllers, errors and versions |
| `delivery` | `/swift-server-skills:delivery` | Package kinds, CI workflows, releases, images, the deployment contract and each platform's deploy |
| `authentication` | `/swift-server-skills:authentication` | Users: accounts, sessions, tokens and their signing keys, passwords, attempt limits, authorization in layers (Phase 3) |

## How they work together

Each skill owns its topic, and each rule has one home in one skill. Where a task reaches a sibling's topic, the skill names that sibling, such as "every Swift file follows the **code-style** skill", and the agent loads it. Every skill also installs and works on its own.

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
skills/
├── architecture/
│   ├── SKILL.md, agents/openai.yaml
│   ├── references/                 checklists.md, system.md, packages.md, stack.md,
│   │                               use-cases.md, grpc.md, events.md, composition.md,
│   │                               security.md, valkey.md, testing.md, conventions.md
│   └── scripts/                    swift_ci.sh, check_boundaries.sh, common.sh
├── code-style/
│   ├── SKILL.md, agents/openai.yaml
│   ├── references/                 checklists.md, style.md
│   └── scripts/                    check_style.sh, common.sh
├── persistence/
│   ├── SKILL.md, agents/openai.yaml
│   └── references/                 postgres.md
├── temporal/
│   ├── SKILL.md, agents/openai.yaml
│   └── references/                 checklists.md, workflows.md
├── http-api/
│   ├── SKILL.md, agents/openai.yaml
│   └── references/                 checklists.md, gateway.md
├── delivery/
│   ├── SKILL.md, agents/openai.yaml
│   └── references/                 checklists.md, dokploy.md
└── authentication/                 Phase 3
CLAUDE.md                           the rules for changing the skills
PLAN.md                             the plan this repository is built by
```

## License

MIT. See [LICENSE](LICENSE).
