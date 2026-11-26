# Swift Server Skills

[![Validate](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Agent skills](https://agentskills.io) that teach Claude and Codex to design, build, review and ship Swift server backends: gRPC microservices behind a Hummingbird gateway, or a modular monolith, with Postgres row-level security, Valkey and Temporal. They ship as one plugin, `swift-server-skills`, and each skill owns one topic.

## Skills

| Skill | In Claude Code | Decides |
|---|---|---|
| `architecture` | `/swift-server-skills:architecture` | How a backend splits into services or modules, the targets of each, Core's shapes, the adapters, persistence, events, workflows, composition and configuration, test targets, names and folders |
| `code-style` | `/swift-server-skills:code-style` | How the Swift reads: errors and typed throws, building values before a call, concurrency, access control and imports, Foundation, documentation comments, formatting |
| `delivery` | `/swift-server-skills:delivery` | Package kinds, CI workflows, releases, images, the deployment contract and each platform's deploy |
| `authentication` | `/swift-server-skills:authentication` | Users: accounts, sessions, tokens and their signing keys, passwords, attempt limits, authorization in layers |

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
├── code-style/
├── delivery/
└── authentication/
CLAUDE.md                           the rules for changing the skills
PLAN.md                             the plan this repository is built by
```

## License

MIT. See [LICENSE](LICENSE).
