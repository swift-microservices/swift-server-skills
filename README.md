# Swift Server Skills

[![Validate](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml/badge.svg)](https://github.com/swift-microservices/swift-server-skills/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Agent skills](https://agentskills.io) that teach Claude and Codex to design, build, review and ship Swift server backends: gRPC microservices behind a Hummingbird gateway, or a modular monolith, with Postgres row-level security, Valkey and Temporal. They ship as one plugin, `swift-server-skills`, whose [skills](swift-server-skills/README.md) are built to work together.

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
.claude-plugin/marketplace.json     the Claude Code marketplace
.agents/plugins/marketplace.json    the Codex marketplace
swift-server-skills/                the plugin
├── .claude-plugin/plugin.json
├── .codex-plugin/plugin.json
├── README.md                       its skills
└── skills/
CLAUDE.md                           the rules for changing the skills
PLAN.md                             the plan this repository is built by
```

## License

MIT. See [LICENSE](LICENSE).
