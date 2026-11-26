# Swift Server Skills

A plugin of agent skills for Swift server backends, each owning one topic and built to work together: one decides the architecture, one how the Swift reads, one how packages ship, and one how users sign in.

## Skills

| Skill | In Claude Code | Decides |
|---|---|---|
| `architecture` | `/swift-server-skills:architecture` | How a backend splits into services or modules, the targets of each, Core's shapes, the adapters, persistence, events, workflows, composition and configuration, test targets, names and folders |
| `code-style` | `/swift-server-skills:code-style` | How the Swift reads: errors and typed throws, building values before a call, concurrency, access control and imports, Foundation, documentation comments, formatting |
| `delivery` | `/swift-server-skills:delivery` | Package kinds, CI workflows, releases, images, the deployment contract and each platform's deploy |
| `authentication` | `/swift-server-skills:authentication` | Users: accounts, sessions, tokens and their signing keys, passwords, attempt limits, authorization in layers |

## How they work together

Each skill owns its topic, and each rule has one home in one skill. Where a task reaches a sibling's topic, the skill names that sibling, such as "every Swift file follows the **code-style** skill", and the agent loads it. Every skill also installs and works on its own.

## Layout

```
skills/
├── architecture/
├── code-style/
├── delivery/
└── authentication/
```
