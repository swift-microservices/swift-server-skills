# Plan: swift-server-skills

**Status:** Phases 0 to 1c are merged, and Phase 3's authentication skill is in review (2026-11-27). Phase 2, the monolith, is left for later.
**Replaces:** `PLAN-skills-repository.md` (2026-11-26), which is no longer on disk. Nothing in it was approved.

## In short

We build a new repository, `swift-microservices/swift-server-skills`, that ships one Claude Code plugin holding a small set of Swift server skills designed to work together:

1. The current `swift-microservices-architect` skill, split so each skill owns one topic: architecture stays the backbone, while delivery (CI/CD and deployment) and code style become skills of their own.
2. The architecture skill gains a second shape, the **modular monolith**, after we agree on it card by card. A module looks like today's service except for how it is composed and the public API it offers other modules.
3. A new **authentication** skill, which brings back what the last release took out (sessions, refresh tokens, passwords, attempt limits, signing-key rotation) and adds what the monolith needs.

No related or third-party skill is named anywhere. No evals are written or run: they are left to a separate, later plan. Temporal and caching skills may come later, each in a plan of its own, if this set works well.

The end state, as decided:

```
swift-server-skills/                         the repository, the marketplace and the plugin
├── .claude-plugin/marketplace.json          the plugin's entry: "source": "./", "strict": false, its skills
├── .codex-plugin/plugin.json                the Codex plugin
├── .agents/plugins/marketplace.json         the Codex marketplace
├── skills/
│   ├── architecture/                        system shapes, a module's targets, Core, adapters, composition
│   ├── code-style/                          how the Swift reads
│   ├── persistence/                         Postgres, roles, row-level security, migrations
│   ├── temporal/                            workflows, activities, the worker
│   ├── http-api/                            the gateway's HTTP API
│   ├── delivery/                            CI/CD, releases, images, deployment
│   └── authentication/                      users, tokens, sessions, passwords
├── CLAUDE.md                                the rules for changing the skills
├── README.md   PLAN.md   LICENSE   .github/
```

## Contents

- [How to run this plan](#how-to-run-this-plan)
- [What Anthropic's guidance says today](#what-anthropics-guidance-says-today)
- [Words used in this plan](#words-used-in-this-plan)
- [Phase 0: The repository and the plugin](#phase-0-the-repository-and-the-plugin)
- [Phase 1: Split the architect skill](#phase-1-split-the-architect-skill)
- [Phase 1b: Split architecture further](#phase-1b-split-architecture-further)
- [Phase 1c: One skill per topic](#phase-1c-one-skill-per-topic)
- [Phase 1d: Architecture down to structure](#phase-1d-architecture-down-to-structure)
- [Phase 2: The modular monolith](#phase-2-the-modular-monolith)
- [Phase 3: The authentication skill](#phase-3-the-authentication-skill)
- [Phase 4: First release](#phase-4-first-release)
- [Later, not in this plan](#later-not-in-this-plan)
- [Decision log](#decision-log)
- [Sources](#sources)

---

## How to run this plan

These rules are for the agent that carries the plan out. Read them before every session.

**Decisions**

1. Read this file top to bottom, then resume at the first card in the [Decision log](#decision-log) that has no choice.
2. Put one card to Zaid at a time with the AskUserQuestion tool:
   - The question in one plain sentence, ending in a question mark.
   - Two or three options, the recommended one first with "(Recommended)" in its label.
   - Each option's description says, in one sentence, what changes for code or for the repository.
   - Each option's `preview` holds its sample: the file tree, the Swift, the JSON or the table from the card, at most about 20 lines.
   - Up to three questions in one call, only when they belong to the same card.
3. When Zaid answers, write the choice into the Decision log with the date and any words he added. If he picks "Other" or edits an option, rewrite the sample his way and show it once more before logging it.
4. Never reopen a logged decision unless Zaid does.
5. A rule, shape or name that no card covers gets a new card in the same format before anything is written. Add it to the log.

**Writing**

6. Nothing goes into a skill before its card is decided.
7. Every new or rewritten file is shown to Zaid before it is committed: open it in the file pane, list in plain words what it says that is new, and wait for his approval. Text moved without changes is listed as a move (from, to), so he reads the list instead of the text again.
8. Use the skill-creator skill for every skill ([how](#using-skill-creator)).
9. The rules in today's `swift-microservices-architect-skill/CLAUDE.md` still apply unless a card here changes them: one home per rule, Bookshelf as the only example system, examples that follow the code style, no history or dates in skills, one term per concept.

**Limits**

10. No related or third-party skills: no skill tells the agent to invoke, install or read a skill outside this plugin.
11. No evals: don't write, run or plan them, and don't ask cards about them.
12. Don't run `swift build`, `swift test` or Linux checks unless Zaid asks. The repository's own skill checks (validators, link checks) are fine.
13. Stay in scope. An idea outside this plan goes to [Open ideas](#open-ideas) for Zaid, not into a skill.
14. Creating or renaming a GitHub repository, pushing, opening a pull request or making a repository public happens only when Zaid says so, each time. A branch per phase.
15. Commit messages and pull requests describe the change itself and never name another project as the model for it ("in the style of X").

### Using skill-creator

At the start of each skill's writing, invoke `anthropic-skills:skill-creator` with the Skill tool and follow its "Creating a skill" steps this way:

| skill-creator step | In this plan |
|---|---|
| Capture intent | Answered by the skill's cards in the Decision log; confirm the four answers with Zaid in one short message |
| Interview and research | The cards themselves; research only where a card says so |
| Write the SKILL.md | Write it, then show it to Zaid (rule 7) |
| Skill writing guide | Applies where it doesn't contradict a decided card (voice is card D6) |
| Test cases, running and evaluating, improving, description optimization, blind comparison | Skipped. They are evals, left to a later plan |
| `scripts/quick_validate.py` | Run on each skill folder as a frontmatter check |

---

## What Anthropic's guidance says today

Read on 2026-11-27 from the pages in [Sources](#sources). Each line says what this plan does with it.

**Plugins and marketplaces**

| Guidance | What we do |
|---|---|
| A plugin is a folder with `.claude-plugin/plugin.json`; only `name` is required. Every other folder (`skills/`, `agents/`, `hooks/`) sits at the plugin's root, and `skills/` is found automatically | None in the end: the marketplace entry is the manifest, with `strict: false` and a `skills` list, as in anthropics/skills (D1) |
| A plugin's skills run as `/<plugin>:<skill>` and install as `<plugin>@<marketplace>` | The names in card D2 |
| A marketplace is `.claude-plugin/marketplace.json` with `name`, `owner` and `plugins`; a plugin's `source` may be a relative folder such as `./swift-server-skills`. One marketplace repository may hold many plugins | Card D1 |
| `claude plugin validate --strict` fails on warnings too, for CI | Card D8 |
| A `version` in `plugin.json` keeps users on their copy until it changes; without one they follow every commit | The release workflow bumps it |
| Plugins can depend on other plugins (`dependencies`, resolved from tags named `<plugin>--v<version>`; `claude plugin tag --push` makes them) | Not used now. An option if Temporal or caching later ship as plugins of their own |
| Names starting `claude-`, `anthropic-` or `cc-plugin-` are reserved | `swift-server-skills` is fine |

**Skills**

| Guidance | What we do |
|---|---|
| `name`: at most 64 characters, lowercase letters, digits and hyphens, the same as its folder, without "anthropic" or "claude" | Card D2 |
| `description`: third person, what the skill does and when to use it, at most 1,024 characters; Claude Code shows at most 1,536 characters of it. skill-creator asks for descriptions a little "pushy", since Claude tends to under-use skills | Card S3 |
| Portable frontmatter is `name`, `description`, `license`, `compatibility`, `metadata`, `allowed-tools`. Claude Code's own keys (`when_to_use`, `paths`, `argument-hint`, …) are refused when a skill is uploaded to claude.ai or the API | Card D4 |
| `SKILL.md` under 500 lines and about 5,000 tokens; references one level deep; a reference over 100 lines starts with its contents | Each skill |
| After compaction, Claude Code re-attaches the first 5,000 tokens of each invoked skill, within 25,000 tokens shared by all of them | Each `SKILL.md` stays near 3,500 tokens, so four skills fit together |
| A skill that covers variants keeps the workflow and the choice in `SKILL.md` and a reference per variant (skill-creator's "domain organization") | Microservices and modular monolith as two references of one skill (card D3) |
| Scope each skill as a coherent unit that composes with others; a skill too narrow forces several to load for one task | Card D3 |
| Sibling skills point at each other by name in prose: Engineering's `architecture` says "See the **system-design** skill for…" | Card D7 |
| Gotchas belong in `SKILL.md`; give a default rather than a menu; explain why rather than shout | Carried over from today's CLAUDE.md |
| A script is run, never read, and only its output enters the context | Carried over |
| Anthropic recommends evaluations early | Recorded: evals are left to a later plan |

**What Anthropic's own repositories show**

| Repository | Layout | Names |
|---|---|---|
| `anthropics/knowledge-work-plugins` | A marketplace at the root; each plugin in its own folder (`engineering/`) with `.claude-plugin/plugin.json`, a `README.md` and `skills/<name>/SKILL.md` | Plugin: a domain noun (`engineering`). Skills: topic nouns (`system-design`, `code-review`, `deploy-checklist`, `testing-strategy`) |
| `anthropics/skills` | One marketplace with several plugins over one `skills/` folder (`"source": "./"`, `strict: false`, a `skills` list per plugin) | `pdf`, `docx`, `skill-creator` |
| `anthropics/claude-plugins-official` | `plugins/<name>/` per plugin | Plugin names in kebab case |

Engineering's skills are short (the five read here run 33 to 118 lines, with no references) and their frontmatter is `name` and `description`, with `argument-hint` on the ones used as commands. Their bodies follow one skeleton: a title, `## Usage`, then `## How It Works` or `## Framework`, `## Output` (a template of what they hand back) and `## Tips`.

---

## Words used in this plan

- **Plugin**: what users install; it bundles our skills. **Marketplace**: the catalog file that tells Claude Code where the plugin is.
- **Skill**: a folder with `SKILL.md`, loaded when a task matches its description. **Reference**: a file in a skill's `references/`, read only when `SKILL.md` sends the agent there.
- **Sibling skill**: another skill in this plugin.
- **Module**: one capability of a modular monolith (Catalog, Loans), with its own targets and data, like a service without its own process.
- **Module API**: what a module lets other modules use. Everything else in the module is hidden.
- **Local package**: a Swift package in a folder of the same repository, used with `.package(path:)`.

---

## Phase 0: The repository and the plugin

**Goal:** an empty repository with the agreed layout, names and checks, and this plan committed to it.

**Steps**

1. Put cards D0 to D9 to Zaid, in order.
2. With his go-ahead, create or rename the repository (D0), on a branch `set-up-repository`.
3. Write the skeleton: marketplace, `plugin.json`, an empty folder per skill, `README.md`, `CLAUDE.md` adapted from today's (changed only where cards decided), `LICENSE`, and the checks from D8. Check Codex's current plugin documentation before writing its files, if D1 keeps Codex.
4. Commit this plan as `PLAN.md` at the root, so it travels with the repository.
5. Show Zaid every new file (rule 7). Commit when he approves.

#### D0 · Which repository

**Decide:** where `swift-server-skills` lives. The organization already has an empty private repository named `skills`.

- **A. Rename `skills` to `swift-server-skills` (Recommended).** Nothing is lost, since it is empty, and the organization doesn't keep a second, unused skills repository.
- **B. Create `swift-server-skills` new.** `skills` stays as it is, for Zaid to keep or delete himself.

Second question: **private until the first release, then public (Recommended)**, or public from the start?

#### D1 · Where the plugin sits in the repository

**Decide:** the folder layout.

**A. Engineering's layout: the marketplace at the root, the plugin in its own folder (Recommended).** The same shape as `anthropics/knowledge-work-plugins`. A second plugin later, such as a Temporal one, is a new folder beside it.

```
swift-server-skills/
├── .claude-plugin/marketplace.json     { "plugins": [{ "name": "swift-server", "source": "./swift-server" }] }
├── swift-server/
│   ├── .claude-plugin/plugin.json
│   ├── README.md
│   └── skills/<each skill>/
└── README.md  CLAUDE.md  LICENSE  .github/
```

```
/plugin marketplace add swift-microservices/swift-server-skills
/plugin install swift-server@swift-server-skills
```

**B. One plugin at the root, as today's repository is.** One folder level less; a second plugin later means moving files.

```
swift-server-skills/
├── .claude-plugin/plugin.json
├── .claude-plugin/marketplace.json     { "plugins": [{ "name": "swift-server", "source": "./" }] }
├── skills/<each skill>/
└── README.md  CLAUDE.md  LICENSE  .github/
```

Second question: **keep shipping for Codex and the skills CLI too, as today (Recommended)**, or Claude Code only? Keeping them means a `.codex-plugin/plugin.json`, a Codex marketplace file and `agents/openai.yaml` in each skill.

#### D2 · Plugin and skill names

**Decide:** what users type and see.

**A. Plugin `swift-server`; each skill prefixed `swift-server-` (Recommended).** A skill's name stays unique wherever it is installed: the skills CLI and Codex put every skill in one flat folder, where Engineering's `architecture` already sits on Zaid's machine.

```
swift-server-architecture      /swift-server:swift-server-architecture
swift-server-code-style        /swift-server:swift-server-code-style
swift-server-delivery          /swift-server:swift-server-delivery
swift-server-authentication    /swift-server:swift-server-authentication
later: swift-server-temporal, swift-server-caching
```

**B. Plugin `swift-server`; bare topic names, as Engineering's skills are.** Shortest in Claude Code, but `architecture` collides with Engineering's `architecture` wherever skills install flat.

```
architecture      /swift-server:architecture
code-style        /swift-server:code-style
delivery          /swift-server:delivery
authentication    /swift-server:authentication
```

Anthropic's best practices also suggest gerund names (`building-…`); they call noun names acceptable, and Engineering uses nouns, so neither option uses gerunds.

#### D3 · The skills in the first release

**Decide:** how many skills, and where the modular monolith goes.

**A. Four skills (Recommended).** Code style becomes its own skill because it applies to any Swift server code, libraries included, and today's skill already says a backend built another way "takes only Core's shapes and the code style".

| Skill | Owns |
|---|---|
| `architecture` | Splitting a system, the two shapes, a module's or service's targets, Core's shapes, adapters, persistence, events, workflows, composition, configuration, test targets, names and folders |
| `code-style` | How Swift reads: errors and typed throws, build then call, concurrency, access control and imports, Foundation, documentation comments, formatting |
| `delivery` | Package kinds, CI workflows, releases, images, the deployment contract, Dokploy |
| `authentication` | Users: accounts, sessions, tokens and their keys, passwords, attempt limits, authorization layers |

**B. Three skills.** Code style stays inside the architecture skill, as today; fewer skills to load for one task.

Second question, where the modular monolith goes:

- **Inside the architecture skill, as a second shape (Recommended).** `SKILL.md` asks which shape the system has, and `references/microservices.md` and `references/modular-monolith.md` hold what differs. This is skill-creator's pattern for a skill with variants, and matches "very similar except the composition and each module's public API".
- **A skill of its own**, `modular-monolith`, that leans on the architecture skill for every shared shape. Two skills load for every monolith task.

Temporal workflows, Valkey and Kafka events stay in the architecture skill until their own skills come, in later plans.

#### D4 · Frontmatter and manifests

**Decide:** what each `SKILL.md` header and `plugin.json` hold.

**A. Engineering's: `name` and `description` only in `SKILL.md`; author, license, version and keywords once, in `plugin.json` (Recommended).** One home per fact.

```yaml
---
name: authentication
description: Authenticates users of Swift server backends. Use when adding sign-in, …
---
```

**B. Today's: `license` and `metadata` too.** They travel with the skill when the skills CLI copies only its folder; the checks keep them equal to `plugin.json`'s.

```yaml
---
name: authentication
description: Authenticates users of Swift server backends. Use when adding sign-in, …
license: MIT
metadata:
  author: Zaid Rahhawi
  tags: swift, server-side-swift, authentication, jwt
---
```

Either way, no Claude Code-only key (`argument-hint`, `when_to_use`, `paths`), since those fail uploads to claude.ai and the API. `plugin.json` for both:

```json
{
  "name": "swift-server-skills",
  "version": "1.0.0",
  "description": "Architecture, authentication, code style and delivery for Swift server backends.",
  "author": { "name": "Zaid Rahhawi" },
  "repository": "https://github.com/swift-microservices/swift-server-skills",
  "license": "MIT",
  "keywords": ["swift", "server-side-swift", "microservices", "modular-monolith"]
}
```

#### D5 · The sections of a SKILL.md

**Decide:** one skeleton every skill follows.

**A. Engineering's skeleton, with the sections a larger skill needs (Recommended).**

```markdown
# Swift Server Authentication
One paragraph: what this skill decides.

## Usage          when it applies, and which sibling covers what it doesn't
## How it works   the shape and its hard rules
## Checklists     which checklist a task copies (they live in references/checklists.md)
## Output         what a plan, a change or a review hands back
## Gotchas        mistakes that compile and fail later
## References     | file | read when |
## Scripts        | script | purpose | arguments |
## Tips
```

**B. Today's sections**, the headings NVIDIA's SkillEvaluator looks for: Purpose, Examples, the shape, Who owns what, Code style, Troubleshooting, Prerequisites, Available Scripts, Limitations, References, Instructions. If D8 keeps SkillEvaluator, option A shows up there as missing headings, which the baseline would record as accepted.

#### D6 · Voice

**Decide:** how sentences in the skills are written. Today's CLAUDE.md asks for declarative sentences; skill-creator asks for the imperative.

- **A. Rules describe, steps instruct (Recommended).** A rule says what the code is; a checklist line or a step says what to do. Engineering's skills read this way.
  - Rule: "A use case maps every error to one of its own cases before it leaves Core."
  - Step: "Map every error the use case catches to one of its cases."
- **B. Declarative everywhere, as today.**
- **C. Imperative everywhere, as skill-creator suggests.** "Map every error to one of the use case's cases before it leaves Core."

#### D7 · How sibling skills hand off

**Decide:** how one skill sends the agent to another.

**A. By name, in prose, where the sibling's topic begins (Recommended).** Engineering's pattern. Each skill folder still installs and works alone, says which sibling it assumes, and never links into a sibling's files.

```markdown
<!-- architecture/SKILL.md -->
Every Swift file follows the **code-style** skill. Load it before writing
or reviewing Swift; this skill doesn't restate it.

<!-- authentication/SKILL.md -->
Where a token is checked and bound is the transport's shape in the
**architecture** skill; this skill decides what the token holds and who issues it.
```

**B. Also link into siblings' files** through Claude Code's `${CLAUDE_PLUGIN_ROOT}`, so a reference is read directly. Works only inside a Claude Code plugin; breaks Codex and the skills CLI.

Rules that come with either: one home per rule across the whole plugin; one list of terms and one example system, Bookshelf, in the root `CLAUDE.md`; descriptions that never claim the same task twice.

#### D8 · The repository's checks and releases

**Decide:** what runs on every pull request.

**A. Today's checks, adapted to several skills (Recommended).** `check_skill.py` run per skill, plus two checks across skills: no description claims another's task words, and no link points into a sibling's folder. `claude plugin validate --strict`, SkillEvaluator Tier 1 and Tier 2, skill-creator's `quick_validate.py`, the semver labels, the Release workflow and Dependabot.

**B. Start small.** `claude plugin validate --strict`, `quick_validate.py` and a link check; the rest once the skills settle.

#### D9 · The order of the next phases

**Decide:** whether the monolith comes before authentication.

- **A. Split, then the monolith, then authentication (Recommended).** Authentication is written once, for both shapes: in a microservice system every service checks the token again, in a monolith one process checks it once.
- **B. Split, then authentication, then the monolith.** Authentication arrives sooner, and gets a second pass when the monolith lands.

The phases below are in option A's order. If Zaid picks B, run Phase 3 before Phase 2.

---

## Phase 1: Split the architect skill

**Goal:** three skills (or two, per D3) holding today's guidance unchanged, minus everything that named a third-party skill. No rule changes in this phase, so Zaid reads a list of moves plus a short diff, not the whole skill again.

**Source:** `swift-microservices-architect-skill` at its `1.11.0` release (commit `8aa4153`).

**Steps**

1. Put cards S1 to S3 to Zaid.
2. Invoke skill-creator for each skill ([how](#using-skill-creator)).
3. Move each file or section to its new home per S1, text unchanged, except:
   - Delete `references/related-skills.md`, Prerequisites' line of related skills, Verify's line about invoking them, and every mention of `system-design`, Engineering's `architecture`, `code-review`, `deploy-checklist`, `temporal-developer`, `supabase-postgres-best-practices`, the `valkey` skill, `swift-testing-pro`, `swift-concurrency-pro` and `swift-api-design-guidelines-skill`. A checklist line that named one keeps its task and drops the name: "Design the workflow with temporal-developer: waiting, handlers, compensation, versioning" becomes "Design the workflow: waiting, handlers, compensation, versioning". It gains no new text in place of the skill.
   - A link that now crosses into a sibling becomes a mention of the sibling by name (D7).
   - Headings follow D5, and sentences D6 only where a sentence is touched anyway.
4. Write each `SKILL.md` around the moved text, with S3's descriptions.
5. Run the checks from D8.
6. Show Zaid: the list of moves; then, as one diff, only what changed (the new `SKILL.md` parts, the removed lines, the rewritten mentions). Commit when he approves.

#### S1 · What moves where

**Decide:** approve the map, or move rows. "Architecture" means the `architecture` skill, and so on.

| Today | Goes to | Note |
|---|---|---|
| `SKILL.md`: Purpose, Examples, The shape, A service's package, Who owns what, Troubleshooting, Limitations | Architecture's `SKILL.md` | The signing-key gotcha goes to authentication in Phase 3 |
| `SKILL.md`: Code style, and `style.md` | Code style's `SKILL.md` and `references/style.md` | Architecture keeps one hand-off line (D7) |
| `system.md`, `packages.md`, `stack.md`, `use-cases.md`, `persistence.md`, `composition.md`, `testing.md`, `conventions.md` | Architecture | `stack.md` keeps every library until Phase 3 moves the authentication ones |
| `grpc.md`, `gateway.md` | Architecture | They become the microservices shape in Phase 2 |
| `workflows.md`, `events.md` | Architecture | Until the Temporal and events skills, in later plans |
| `security.md`: trust model, mutual TLS, Postgres, secrets, webhooks | Architecture | Process identity stays with the system's shape |
| `security.md`: user tokens, signing keys, authorization | Architecture for now | Phase 3 moves them to authentication |
| `delivery.md`, `delivery-dokploy.md` | Delivery | |
| `checklists.md`: Set up CI/CD, and Prepare for production's release lines | Delivery | |
| `checklists.md`: Review a backend's style lines | Code style, as its own Review checklist | |
| `checklists.md`: every other checklist | Architecture | |
| `related-skills.md` | Deleted | With every line that names a third-party skill |
| `scripts/check_boundaries.sh` | Architecture | |
| `scripts/check_style.sh` | Code style | |
| `scripts/swift_ci.sh`, `scripts/common.sh` | Card S2 | |
| `agents/openai.yaml` | One per skill, if D1 keeps Codex | |
| `evals/` | Not copied; it stays in the old repository | |

#### S2 · Where the build script lives

**Decide:** the home of `swift_ci.sh`, which runs `swift build` and `swift test` with the flags CI applies. Every code task's Verify runs it, and delivery describes the CI that applies the same flags.

- **A. In architecture (Recommended).** Every task that changes code runs Verify, so the skill doing the work carries the script; delivery names it ("the **architecture** skill's `scripts/swift_ci.sh` reproduces these checks").
- **B. In delivery.** Architecture's Verify runs plain `swift build` and `swift test`, and names delivery for CI's flags.
- **C. A copy in each**, with a check that both stay identical.

#### S3 · The descriptions

**Decide:** approve or edit each. Drafts, third person, "Use when" within the first 60 characters, each claiming only its own tasks. Today's description loses CI/CD, Dokploy, JWT auth and code style to the siblings.

- **architecture:** "Architects and checks Swift server backends. Use when planning a Swift backend or splitting it into services or modules, adding a service, module, endpoint, use case, repository, migration, webhook, multi-tenant table, background job, event or durable Temporal workflow, drawing a Swift server's module boundaries or writing its Package.swift, wiring configuration and graceful shutdown, naming server types and targets, setting up a package's tests, or reviewing a Swift server's architecture. Builds gRPC microservices behind a Hummingbird gateway, or a modular monolith, with Postgres row-level security, Valkey and Temporal. Not for iOS, macOS or SwiftUI apps. Applies even when the user doesn't name the architecture."
- **code-style:** "Writes and reviews Swift server code in one style. Use when writing, refactoring or reviewing Swift in a server package or library: typed throws and a use case's do and catch, building values before a call, concurrency and Sendable, access control and imports, Foundation, documentation comments and swift-format. Reads like Apple's sample code: straight-line async code, one catch per outcome, no helper methods in use cases. Not for SwiftUI or app UI code. Applies to any Swift server code, whatever its framework."
- **delivery:** "Ships Swift server packages. Use when setting up a package's CI/CD, a library's release, a service's container image, a deployment to Dokploy or another platform, preparing a backend for production, or fixing a CI failure in a Swift server package. Builds on GitHub Actions workflows from swift-microservices/ci. Not for iOS or macOS app distribution."
- **authentication** is drafted in Phase 3, card A8.

---

## Phase 1b: Split architecture further

**Goal:** three more skills cut out of `architecture` with their text unchanged, as Phase 1 did, and delivery's main reference folded into its `SKILL.md`. Zaid asked for it after Phase 1 merged: "Are you sure we can't split architecture further to optimize and cleanup things?"

What the numbers showed: only `SKILL.md` is always loaded (about 2,900 tokens); the 14 references load on demand, so a split saves no tokens on its own and adds a description to every turn's listing. A split pays off where a part stands alone: `gateway.md` has the fewest links in (6); persistence the most (26); Temporal appears in 12 of 14 references.

**Steps:** record P1 to P4; move the files and checklists; fold `delivery.md` into delivery's `SKILL.md`; re-point every link and mention; write the three new `SKILL.md` files; update the manifests, `README.md`, `CLAUDE.md` and the baselines; run the checks; show Zaid the moves and the changed text.

#### P1 · Which parts leave architecture

Decided: `http-api` (`gateway.md`), `persistence` (`persistence.md` without Valkey) and `temporal` (`workflows.md`), now. Events stay until Phase 2's M6.

#### P2 · Reference names

Decided: what every task of a skill needs lives in its `SKILL.md`, so `delivery.md` folds into delivery's `SKILL.md`; a reference is named for its topic, never the skill's own name (`dokploy.md`, `gateway.md`, `postgres.md`, `workflows.md`).

#### P3 · The map

Decided: each new skill takes its reference, its checklist and its gotchas; `stack.md` (every version), the composition roots and `security.md` stay in architecture, and so does Valkey, as `valkey.md`, until a caching skill.

#### P4 · The descriptions

Decided: the full drafts for `http-api`, `persistence` and `temporal`; architecture's drops the tasks they claim (migration, multi-tenant table, background job, durable Temporal workflow).

---

## Phase 1c: One skill per topic

**Goal:** Zaid's list of 2026-11-27, with the monolith left for later: every skill keeps its checklists in its `SKILL.md`; testing, gRPC and events become skills; Valkey joins persistence; http-api is renamed; code-style keeps only how Swift reads; temporal is rewritten as `workflows.md`, `activities.md` and `transport.md` with examples in the style of swift-temporal-sdk's documentation; and authentication becomes a skill, rebuilt from what 1.11.0 removed, asking whether other APIs will verify its tokens before serving a JWK Set.

It lands as three pull requests: the restructure, then temporal, then authentication.

#### C1 · What code-style holds

Decided: how Swift reads, only. "Building the established way" moves to architecture's `system.md`.

#### C2 · The HTTP skill's name

Decided: `hummingbird`.

#### C3 · The gRPC skill's name

Decided: `grpc`, with `contracts.md`, `handlers.md` and `transports.md`.

#### C4 · The descriptions

Decided: the drafts for `grpc`, `events` and `testing`, and the changed ones for `hummingbird`, `persistence` (with Valkey) and `architecture` (without Kafka events and tests).

## Phase 1d: Architecture down to structure

**Goal:** Zaid's request of 2026-11-27: `architecture` mirrored the old all-in-one skill's architecture references, so it is cut down to the architecture and the project's hierarchy, and what is a technology or a capability becomes a skill of its own, so the plugin still writes code end to end as the old skill did. Zaid asked for the work to be done overnight and reviewed as one pull request, so these decisions were made without cards; each lists what was weighed, for him to reverse in review.

#### F1 · Core's shapes

Decided in review: use case design stays in `architecture`. Zaid: "use case design should be part of architecture skill". `architecture`'s references hold it in four files: `use-cases.md` (a use case's files, its body, authorization, logging), `models.md` (domain models, errors, repositories and commands, ports, and their names), `transactions.md` and `system-use-cases.md`; its Troubleshooting takes the two transaction gotchas. The overnight draft had made them a `use-cases` skill, because the adapter skills pointed at them as a topic of their own.

#### F2 · The executable

Decided: three skills from `composition.md`. `executable` (commands, composition roots and their sections, the `ServiceGroup`, graceful shutdown; `roots.md` holds Serve's, Migrate's and the worker's roots), `configuration` (providers, defaults, readers and keys), and `observability` (logging setup, metrics and tracing, health). The gateway's root moves to `hummingbird`'s `transport.md`, beside the upstream clients it builds, and the worker's graceful shutdown rule to `temporal`'s `transport.md`. Weighed: one `executable` skill holding all of `composition.md` (one load, 420 lines); rejected because each is a technology users ask about by name (swift-configuration, swift-otel, swift-service-lifecycle), and most tasks need only one of them.

#### F3 · Verify, the build script and Prepare for production

Decided: they move to `delivery`. Verify runs the gate locally, which `delivery` defines, so `scripts/swift_ci.sh` moves with it; Verify still runs `architecture`'s `check_boundaries.sh` and `code-style`'s Verify. Prepare for production is a delivery step, so `delivery`'s description now claims it. This reverses S2 (the script stayed in `architecture`) and S3's delivery description. Weighed: leaving Verify in `architecture`, which saves loading `delivery` at the end of a task; rejected because it kept a CI concern in the architecture skill.

#### F4 · Names

Decided: each skill names what it owns, in a Naming section: `architecture`'s `models.md` (a use case and its models), `grpc`, `persistence`, `temporal`, `events`, `hummingbird`, `configuration` (Keys) and `observability` (labels and metadata keys); `testing`, `security` and `delivery` each take their one name as a bullet. `architecture`'s `conventions.md` keeps the names of services, packages, targets, products and conversion files, and the folders of a service's targets.

#### F5 · Descriptions

Decided: the three new descriptions as written in each `SKILL.md`; `architecture`'s drops configuration and graceful shutdown and claims adding an operation across packages, placing files, and writing a use case, domain model, error, repository or port; `delivery`'s adds verifying a change and preparing for production.

---

## Phase 2: The modular monolith

**Goal:** the architecture skill can build and review a modular monolith as well as microservices, with the module's public API and packaging agreed card by card.

**Steps**

1. **Check today's guidance first.** Spend a few minutes on current sources (Spring Modulith's reference documentation, a widely used .NET modular-monolith guide, and one or two more), then show Zaid one short table: what they agree on, and where this plan's cards follow or differ. No research fan-out. The principles they are expected to share, to be confirmed in that table:
   1. A module is one business capability and owns its data; no other module reads its tables.
   2. A module offers a small, explicit public API (interfaces, value types, its events) and hides everything else, and the build or an architecture test enforces it.
   3. Other modules call that API, never the module's domain types.
   4. Modules react to each other through events, made reliable with an outbox.
   5. A transaction stays inside one module.
   6. Each module's data is separate, most often a schema per module.
   7. Dependencies between modules are declared and never form a cycle.
   8. A module can become a service later by replacing how its API is reached.
2. Put cards M1 to M9 to Zaid.
3. Put card M10, where it goes in the skill, built from his answers.
4. Write the monolith's references and change `SKILL.md`, the plan template and the checklists, with skill-creator. Every sample comes from Bookshelf: Identity, Catalog and Loans become modules of one `bookshelf` app.
5. Show Zaid everything new (rule 7), then commit when he approves.

The samples below are sketches to choose by; their final code follows the code style.

#### M1 · What a module is

**Decide:** a module's targets.

**A. A service without its own process (Recommended).** The same Core and adapter targets a service has. The gRPC target gives way to the module's API and its in-process adapter (M2), and one executable runs every module.

```
bookshelf                       one deployable
├── Catalog module              CatalogAPI, CatalogCore, CatalogPostgres, CatalogInProcess
├── Loans module                LoansAPI, LoansCore, LoansPostgres, LoansResend, LoansInProcess
├── Identity module             IdentityAPI, IdentityCore, IdentityPostgres, IdentityValkey, …
└── Bookshelf                   the executable: one composition root, one ServiceGroup
```

**B. Fewer targets per module.** Core, the API and one target for all of the module's adapters (`LoansAdapters`: Postgres, Resend and the in-process adapter together). Fewer targets in a large monolith, but adapters can import each other again, which a service forbids.

#### M2 · A module's public API

**Decide:** how one module uses another. This is the card the rest leans on.

**A. An API target per module, met through the caller's own port (Recommended).** `CatalogAPI` holds the protocols, value types, errors and events other modules may use, and nothing else of Catalog can be imported. Loans' Core doesn't import it: Loans keeps its own port, `CatalogClient`, exactly as the microservice has it, and a small adapter meets that port with Catalog's API. Loans' Core is the same code in both shapes, and moving Catalog out into a service later swaps one adapter.

```swift
// CatalogAPI: what other modules may ask of Catalog, and nothing more
public protocol BookDirectory: Sendable {
    func book(id: UUID) async throws(BookDirectoryError) -> CatalogBook
}

public struct CatalogBook: Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let isBorrowable: Bool

    public init(id: UUID, title: String, isBorrowable: Bool) { … }
}

// LoansInProcess: Loans' port, met by Catalog's API, in place of GRPCCatalogClient
package struct ModuleCatalogClient: CatalogClient {
    private let directory: any BookDirectory

    package func book(id: UUID) async throws(CatalogClientError) -> Book {
        do {
            let catalogBook = try await directory.book(id: id)
            return Book(catalogBook)
        } catch .notFound {
            throw .notFound
        } catch {
            throw .unavailable
        }
    }
}
```

**B. Other modules call the module's use cases.** `LoansCore` imports `CatalogCore` and calls its use case protocols, made visible for it. Fewer types, but Loans' rules now hold Catalog's models, and extracting Catalog later means rewriting Loans' Core.

```swift
// LoansCore/UseCases/BorrowBook/BorrowBookUseCase.swift
import CatalogCore

let input = GetBookUseCaseInput(bookId: bookId)
let book = try await getBookUseCase(input: input)   // Catalog's model, inside Loans' rules
```

**C. The same gRPC contracts, over grpc-swift's in-process transport.** Nothing changes but the composition root: every module keeps its `XGRPC` target and the protos package, and calls travel in-process. Extraction is a configuration change, but every call between modules is encoded as Protobuf and answered with gRPC status codes, which makes the module API the network contract rather than one shaped for the module.

```swift
// Bookshelf executable (sketch)
let transport = InProcessTransport()
let catalogServer = GRPCServer(transport: transport.server, services: [bookInternalService])
let catalogConnection = GRPCClient(transport: transport.client)
let catalogClient = GRPCCatalogClient(client: catalogConnection)   // the microservice's adapter, unchanged
```

Second question, the names of the two new targets:

- **`XAPI` and `XInProcess` (Recommended):** the module's public API, and the adapter that serves it and meets Core's ports with other modules' APIs (the in-process counterpart of `XGRPC`).
- **`XAPI` and `XModule`**
- **`XContracts` and `XFacade`**, the words .NET modular-monolith guides use.

#### M3 · How modules are packaged

**Decide:** which layouts the skill supports, and which one a new plan proposes. Zaid asked for all three as options; the project records its choice in its plan, as it records its Postgres placement today.

**A. One package; `Package.swift` wires every module's targets.**

```swift
// bookshelf/Package.swift (excerpt)
.target(name: "CatalogAPI"),
.target(name: "CatalogCore", dependencies: [persistence, logging]),
.target(name: "CatalogInProcess", dependencies: ["CatalogCore", "CatalogAPI"]),
.target(name: "LoansCore", dependencies: [persistence, logging]),            // no Catalog target
.target(name: "LoansInProcess", dependencies: ["LoansCore", "LoansAPI", "CatalogAPI"]),
.executableTarget(name: "Bookshelf", dependencies: [/* every module's targets */]),
```

**B. A local package per module, in one repository.** The app's package depends on each module's folder by path. A module's package exports two products: its API, for other modules, and its parts, for the app only.

```
bookshelf/
├── Package.swift                  depends on Modules/* by path
├── Sources/Bookshelf/             the executable
└── Modules/
    ├── Shared/Package.swift       BookshelfAuthentication, BookshelfPersistence, BookshelfTesting
    ├── Catalog/Package.swift      products: CatalogAPI (modules), Catalog (the app)
    └── Loans/Package.swift        depends on ../Catalog for CatalogAPI only
```

```swift
// Modules/Loans/Package.swift (excerpt)
products: [
    .library(name: "LoansAPI", targets: ["LoansAPI"]),
    .library(name: "Loans", targets: ["LoansInProcess", "LoansPostgres"]),
],
dependencies: [
    .package(path: "../Shared"),
    .package(path: "../Catalog"),
],
```

**C. A package per module, each in its own repository.** As B, with `.package(url:from:)`: each module is versioned, tagged and released the way a service is today, and the app pins the versions. Separate ownership and CI, at the cost of a release for every API change.

| | One package | Local packages | A repository per module |
|---|---|---|---|
| Who keeps Loans out of Catalog's internals | The target lists, CI's explicit-import check and `check_boundaries.sh` | The compiler: `package` stops at Catalog's package | The compiler, as with local packages |
| `Package.swift` files | 1 | One per module, plus the app and Shared | One per repository |
| Releases | None | None | A tag per module change |
| Closest to | Today's single service package | The SwiftUI skill's local package per feature | Today's package per service |

Questions: **which layouts does the skill support?** (several may be chosen) and **which one does a new plan propose?** Recommended: support all three, propose **B, local packages**, because it is the only option in one repository where the compiler, not a script, keeps modules apart.

An earlier decision (2026-10-14) said the shared `<Project>Authentication`, `<Project>Persistence` and `<Project>Testing` live inside the monolith's package until a second package needs them. It still holds for layout A; layouts B and C need the `Shared` package from the start.

#### M4 · Access control in each layout

**Decide:** the access level of each kind of declaration.

**A. A module's API is always `public`; what a module's own targets share is `package` (Recommended).** The API reads as the module's surface in every layout, and nothing changes when a module moves into its own package or out into a service.

| Declaration | One package | Local packages, or a repository per module |
|---|---|---|
| A module's API (`CatalogAPI`) | `public` | `public` |
| Shared by a module's own targets (`CatalogCore` to `CatalogPostgres`) | `package`. It reaches every module's targets too, so the target lists keep other modules out | `package`. It stops at the module's package |
| The rest | `internal` or `private` | `internal` or `private` |
| Imports | `public import` only where a `public` declaration needs the module's types, as today | Same |

**B. In one package, `package` for the API too.** No `public` anywhere until a module moves into its own package, when its API turns `public`.

#### M5 · Where a module's data lives

**Decide:** data placement, and one rule.

**A. One database, a schema per module, each module with its own roles (Recommended).** Each module keeps today's two roles (`loans_service` under row-level security, `loans_internal` for administrators and system work), granted only its own schema. The executable's migration list runs every module's migrations in order.

```sql
CREATE SCHEMA loans;
GRANT USAGE ON SCHEMA loans TO loans_service, loans_internal;
-- Catalog's roles get no grant here: Catalog never reads Loans' tables
```

**B. A database per module**, as each service has today. The strongest separation, and the most connection pools to share one server's `max_connections`.

**C. One schema; each module's tables named with its prefix** (`loans_loans`). Simplest, and only convention keeps modules apart.

The rule that comes with any option, to approve: **a transaction never spans two modules.** A change that must reach another module is a call to its API after the commit, an event or a workflow. A gotcha that comes with it: every module's roles hold their own pools in one process, so the pools add up against one Postgres server's `max_connections`.

#### M6 · How modules react to each other

**Decide:** what carries a fact one module publishes and others react to (today: Kafka, through an outbox). Synchronous calls go through the API (M2).

**A. The outbox, relayed inside the process (Recommended).** The publishing module records the event in its outbox in the same transaction, as today. The relay that publishes to Kafka today hands each event to the subscribing modules' handlers instead: system use cases that are safe to run twice. The event's type is part of the publisher's API. Spring Modulith's event publication registry works the same way. A module extracted later points its relay at Kafka.

```swift
// LoansAPI: the event belongs to Loans' public API
public enum LoanEvent: Codable, Sendable {
    case borrowed(LoanBorrowed)
    case returned(LoanReturned)
}

// Bookshelf executable (sketch): the composition root lists each subscriber
let loanEventRelay = InProcessRelay(outbox: loansOutbox, handlers: [catalogLoanEventHandler])
```

Today's CLAUDE.md forbids invented infrastructure such as buses. This option adds one shape, the in-process relay, and no general bus: the root names every subscriber. Zaid decides whether that is acceptable.

**B. Kafka, as between services today.** No new shape; a broker to run for one process.

**C. No events between modules.** A reaction is a call to the other module's API after the commit, or a Temporal workflow when it must survive a crash.

#### M7 · How clients reach the monolith

**Decide:** the public surface. Today the gateway is a separate Hummingbird process calling services over gRPC.

**A. Each module owns its routes (Recommended).** `LoansHTTP` holds Loans' controllers over Loans' own use cases, as `LoansGRPC`'s `XService` does for the microservice, and the executable mounts every module's routes on one router with one set of tiers and one `ErrorMiddleware`. A module's API then holds only what other modules call, the way `XInternalService` holds only what other processes call. Modular-monolith guides mostly put a module's endpoints inside the module. To check in this phase: whether one `openapi.yaml` can be generated per module with swift-openapi-generator's `filter` option, or each module needs its own document.

```
LoansHTTP/         LoanController over LoansCore's use cases
CatalogHTTP/       BookController
Bookshelf/         one Router: every module's routes, the tiers, ErrorMiddleware
```

**B. One HTTP target, today's gateway moved inside the process.** `BookshelfHTTP` keeps one `openapi.yaml`, and its controllers call each module's API. Every operation a client reaches must then also be in a module's API.

**C. gRPC served straight to the apps.** An earlier decision (2026-10-14) holds here: the public listener is server TLS behind the reverse proxy and Cloudflare's Full (Strict) mode, with mTLS only between processes.

#### M8 · Composition

**Decide:** who builds a module's parts.

**A. Each module has one public entry point that builds its parts from its own configuration scope; the app's root composes the modules (Recommended).** In layouts B and C, a module's internals stay `package` because the app never touches them. This loosens today's rule "only an executable reads configuration" to "only an executable or a module's entry point".

```swift
// Modules/Loans: the module's one public entry point (sketch)
public struct LoansModule: Sendable {
    public let services: [any Service]   // for the app's ServiceGroup

    public init(config: ConfigReader, catalog: any BookDirectory, logger: Logger) async throws {
        …  // LoansPostgres' scopes, the use cases and LoansHTTP's routes, from the "loans" scope
    }
}

// Bookshelf executable
let catalogConfig = config.scoped(to: "catalog")
let catalog = try await CatalogModule(config: catalogConfig, logger: logger)
let loansConfig = config.scoped(to: "loans")
let loans = try await LoansModule(config: loansConfig, catalog: catalog.bookDirectory, logger: logger)
```

**B. One composition root builds every part, as a service's executable does today.** Today's rule holds unchanged; in layouts B and C every part the root builds needs a `public` initializer.

Second question, Temporal: **one namespace for the app, with a task queue per module (Recommended)**, or a namespace per module as each service has today?

#### M9 · Moving a module out into a service

**Decide:** approve this rule, or edit it.

> A module becomes a service by: its API's operations becoming `XInternalService` RPCs in `<project>-protos`; `XInProcess` giving way to `XGRPC`; its routes moving to the gateway; its schema moving to a database of its own; its relay publishing to Kafka. Its Core and Postgres targets don't change, and the modules that called it swap one adapter each.

#### M10 · Where it goes in the skill

Built from M1 to M9: a tree of the architecture skill's references after this phase, showing what is shared by both shapes, what is microservices only (likely `grpc.md`, `gateway.md`) and what is new (likely `modular-monolith.md`). Zaid approves the tree before anything is written.

---

## Phase 3: The authentication skill

**Goal:** `authentication`, covering users' authentication and authorization in both shapes, built on the organization's libraries: swift-authentication, swift-authentication-jwt, swift-authentication-grpc and swift-authentication-hummingbird.

**Source of what returns:** `swift-microservices-architect-skill` at `1.10.0` (commit `84f49a7`), the last release before these were removed as "one app's policy".

**Steps**

1. Put cards A1 to A8 to Zaid.
2. Invoke skill-creator ([how](#using-skill-creator)); its "Capture intent" is A1 and A8.
3. Write the skill. Move the user-token, signing-key and authorization sections out of architecture's `security.md` (S1's note), with the authentication libraries' rows from `stack.md`, and leave a hand-off line in their place (D7).
4. Show Zaid everything new and every move (rule 7). Commit when he approves.

#### A1 · What the skill covers

**Decide:** its scope.

**A. Users: who is calling and what they may do (Recommended).** The Identity capability (accounts, credentials, sessions, organizations and who belongs to each), access and refresh tokens, signing keys, checking a token at the edge and in each service or module, `UserIdentity`, `OperationContext.user`, authorization in layers, attempt limits, and answers that don't reveal whether an account exists. How processes prove themselves to each other (mTLS, internal callers), database and broker logins, and webhook signatures stay in architecture's `security.md`.

**B. Everything about who is calling**: users, plus processes (mTLS, `InternalCallerInterceptor`) and providers' webhook signatures. One home for every proof, but the microservices shape then lives in two skills.

#### A2 · What comes back from 1.10.0

**Decide:** pick the items that return (several may be chosen). Each returns as it was, with the owning use cases' names, unless a later card changes it.

- [ ] **Sessions:** a short-lived access token; its lifetime a policy value (`SessionPolicy.accessTokenLifetime`, 15 minutes)
- [ ] **Refresh tokens:** an opaque random secret stored only as its digest, replaced on every refresh in one transaction; a used token presented again ends the whole session
- [ ] **The routes without a caller:** sign-in, refresh and sign-out in the no-caller tier, since their bearer is not an access token
- [ ] **Passwords:** hashed in a provider target off the cooperative pool, the cost a policy value, a password over 72 bytes refused (bcrypt ignores the rest)
- [ ] **Attempt limits:** failures counted per account in Valkey and refused before the secret is checked, as `tooManyAttempts` (gRPC `resourceExhausted`)
- [ ] **Reset codes:** in Valkey as their digest, with an expiry
- [ ] **Answers that reveal nothing:** a reset for an unknown address succeeds and sends nothing; registration is the one exception
- [ ] **Rotating a signing key:** the three steps (add the new public key everywhere, sign with the new private key, remove the old public key once one access-token lifetime has passed)
- [ ] **The JWK Set:** `/.well-known/jwks.json`, served only when something outside the system checks tokens

Not offered: erasing a person's data across services. It is a workflow about data, not about authentication, so it stays out unless Zaid adds it.

#### A3 · Policy values

**Decide:** whether the skill gives numbers.

- **A. Starting values the plan records and may change (Recommended).** Such as 15 minutes for an access token and five failed sign-ins in 15 minutes. A plan gets a working default, and the numbers live in one policy type the service reads from configuration.
- **B. No numbers.** The plan asks for each one, as it asks how Postgres logins work today.

#### A4 · How passwords are hashed

**Decide:** the algorithm. OWASP's Password Storage Cheat Sheet lists Argon2id first and bcrypt for systems that can't use it.

- **A. Search first, then choose (Recommended).** The agent spends a few minutes looking for a maintained Swift package with Argon2id that builds on Linux, then puts a card: that package, or bcrypt.
- **B. bcrypt, as 1.10.0 had it**, through `HummingbirdBcrypt`, which the stack already carries.

#### A5 · Where Identity sits in each shape

**Decide:** approve the two shapes.

```
Microservices   Identity is the one service that signs tokens. The gateway checks a token
                to pick a tier, and every service checks it again (today's rule).
Monolith        Identity is the one module that signs tokens. The HTTP layer checks a token
                once and binds the user for the request; modules read it, and no module
                checks it again, since nothing crosses a process.
```

```swift
// The same line in a use case, in both shapes (sketch)
guard let user = OperationContext.current.user else {
    throw .unauthenticated
}
```

#### A6 · Client SDKs

**Decide:** whether the skill covers the app side of tokens: the generated client's refresh with swift-openapi-token-authentication.

- **A. Server only (Recommended).** Client SDKs are out of scope today, and an app's skill is the better home.
- **B. One reference**, `client-sdk.md`, on the SDK an app uses: `AuthenticationSession` and `AuthenticationMiddleware` over the server's sign-in and refresh routes.

#### A7 · The skill's checklists

**Decide:** approve or edit the list. Each ends in architecture's Verify.

- **Add Identity:** the accounts, sessions and the issuer, in the plan's shape
- **Add sign-in**, and each item A2 brought back: refresh, sign-out, password reset
- **Protect a route or an RPC:** its tier, the handler's gate, the use case's rule, row-level security
- **Rotate a signing key**
- **Review authentication**

#### A8 · The description

**Decide:** approve or edit. A draft:

> "Authenticates users of Swift server backends. Use when adding sign-up, sign-in, sessions, refresh tokens, password reset or password hashing, attempt limits, JWT access tokens and their signing keys, an authenticated or administrators' route or RPC, roles or organizations in a token, or reviewing a Swift server's authentication. Builds on swift-authentication and its JWT, gRPC and Hummingbird packages, with one token issuer. Not for an app's sign-in screens. Applies even when the user only says login or auth."

---

## Phase 4: First release

**Steps**

1. Put cards R1 to R3 to Zaid.
2. Finish `README.md`: installation, one row per skill, how they work together. Show it.
3. With Zaid's go-ahead each time: merge, tag the release, make the repository public (D0).

#### R1 · The first version

- **A. `1.0.0` once Phases 1 to 3 are done (Recommended).** The first release is the whole set.
- **B. `0.1.0` after Phase 1**, then minor releases per phase, reaching `1.0.0` with authentication.

#### R2 · The old repository

**Decide:** what happens to `swift-microservices-architect-skill` once `swift-server-skills` is released.

- **A. Archive it, with a README that points to the new plugin (Recommended).** No two copies of one rule to keep apart.
- **B. Keep both maintained.** Existing installs keep updating, at the cost of every change made twice.
- **C. Leave it as it is and decide later.**

#### R3 · Where people learn the set

**Decide:** the README's order. Recommended: what the set does, installation, one table of skills, then "how they work together": which skill a task loads and which sibling it hands to.

---

## Later, not in this plan

- **Temporal**: `workflows.md` became the `temporal` skill in Phase 1b; the Temporal parts of composition, packages and use cases still sit in architecture.
- **Caching skill** (name set in its plan): Valkey's parts of persistence, composition and security move out. Its own plan.
- **Events skill**, if Kafka grows enough to need one. Its own plan.
- **Evals**: a separate, later plan.

### Open ideas

Ideas the agent meets along the way that this plan doesn't cover go here, one line each, for Zaid to accept or drop.

- **A plugin icon.** `claude plugin validate` warns that the plugin has none (a square PNG, 512 to 2,048 pixels, named by the plugin entry's `icon`); the organization's logo could be exported for it.
- **Codex's portable `plugin.json`.** Moving all three skill repositories to it at once (D1b).

---

## Decision log

The agent fills this in as Zaid answers. Never edit a row he has answered unless he asks.

| Card | Decision | Choice | Date | Zaid's notes |
|---|---|---|---|---|
| D0 | Which repository; private until release? | B: create `swift-server-skills` new, `skills` left as it is; private until the first release | 2026-11-27 | |
| D1 | Layout; keep Codex and the skills CLI? | Flat, as anthropics/skills: `skills/` at the root, the plugin defined only by its marketplace entry (`"source": "./"`, `"strict": false`, a `skills` list), no `plugin.json`; Codex's two files at the root. Keep Codex and the skills CLI | 2026-11-27 | First chose A, Engineering's nested layout; reopened by Zaid after the skeleton landed: "our repo hierarchy doesn't look like anthropics/skills" |
| D1b | Codex's manifest file | A: `.codex-plugin/plugin.json`, as today; the portable `plugin.json` left for a later change across all three skill repositories | 2026-11-27 | |
| D2 | Plugin and skill names | B: bare topic names `architecture`, `code-style`, `delivery`, `authentication`. Accepted: `architecture` collides with Engineering's in flat installs | 2026-11-27 | Later the same day: "swift-server is a bad name, go with swift-server-skills". The plugin is `swift-server-skills`; skills run as `/swift-server-skills:architecture` |
| D3 | Skills in the first release; where the monolith goes | A: four skills (`architecture`, `code-style`, `delivery`, `authentication`); the monolith inside `architecture` as a second shape | 2026-11-27 | |
| D4 | Frontmatter and manifests | A: `name` and `description` only; author, license, version, keywords once, in the marketplace's plugin entry (repeated in Codex's `plugin.json`) | 2026-11-27 | |
| D5 | Sections of a SKILL.md | B: today's sections (Purpose, Examples, …, Troubleshooting, Prerequisites, Available Scripts, Limitations, References, Instructions); topic sections such as The shape are each skill's own | 2026-11-27 | |
| D6 | Voice | A: rules are declarative, checklist lines and steps imperative | 2026-11-27 | |
| D7 | How siblings hand off | A: by name, in bold prose, where the sibling's topic begins; no links into a sibling's files | 2026-11-27 | |
| D8 | Checks and releases | A: today's checks adapted per skill, plus the two cross-skill checks; `claude plugin validate --strict`; `quick_validate.py`; SkillEvaluator; semver labels, Release workflow, Dependabot | 2026-11-27 | |
| D9 | Order of the next phases | A: split, then the monolith, then authentication for both shapes | 2026-11-27 | |
| S1 | What moves where | A: the map as drafted (user tokens, signing keys and authorization stay in architecture until Phase 3); Prepare for production stays in architecture, its release line joins delivery's Set up CI/CD | 2026-11-27 | |
| S2 | Where `swift_ci.sh` lives | A: in architecture; delivery names it | 2026-11-27 | |
| S3 | Descriptions | A for all three: architecture is today's minus CI/CD, deployment, Dokploy and code style (747 characters); code-style the full draft (516); delivery the draft, without "preparing a backend for production" (315) | 2026-11-27 | |
| P1 | Which parts leave architecture | `http-api`, `persistence` and `temporal`, now | 2026-11-27 | Zaid also: "delivery.md is redundant in delivery skill, and delivery-dokploy can simply be called dokploy.md" |
| P2 | Reference names | Fold a skill's every-task reference into `SKILL.md`; name references for their topic, never the skill | 2026-11-27 | |
| P3 | The map | As drafted; Valkey stays in architecture as `valkey.md` | 2026-11-27 | |
| P4 | Descriptions | The full drafts; architecture's drops what the three claim | 2026-11-27 | |
| C1 | What code-style holds | How Swift reads, only; "Building the established way" moves to architecture | 2026-11-27 | Zaid's note read "code-style should focus on." |
| C2 | The HTTP skill's name | `hummingbird` | 2026-11-27 | "http-api is poorly named … the skill should assume hummingbird" |
| C3 | The gRPC skill's name | `grpc` | 2026-11-27 | |
| C4 | Descriptions | The drafts for grpc, events, testing; the changed hummingbird, persistence, architecture | 2026-11-27 | |
| C5 | Temporal's files | `workflows.md` (with starting and reaching runs), `activities.md`, `transport.md` (connecting only) | 2026-11-27 | |
| C6 | Temporal's example style | Focused snippets, one idea each, in the code style | 2026-11-27 | |
| C7 | Rules from the Temporal skill's guides | Determinism in Swift, retries and heartbeats, long-lived runs, cancellation and cleanup | 2026-11-27 | |
| C8 | Transport settings | `transport.md` in grpc, temporal, hummingbird, persistence and events; a new `security` skill for the trust model, mutual TLS, certificates, internal callers and secrets | 2026-11-27 | Zaid: "Each skill, which has transport configuration, should have a unified … transport.md … communicate with a new skill called security" |
| C9 | Webhooks | Removed from every skill | 2026-11-27 | "Webhooks are app-specific stuff and part of the app or the developer's decision, so they should simply go away." |
| C10 | security's description and checklists | The draft; no checklist of its own; architecture and hummingbird drop webhooks and mTLS from theirs | 2026-11-27 | |
| F1 | Core's shapes | In `architecture`: `use-cases.md`, `models.md`, `transactions.md`, `system-use-cases.md` | 2026-11-27 | Zaid, in review: "use case design should be part of architecture skill" |
| F2 | The executable | `executable`, `configuration` and `observability` skills; the gateway's root to `hummingbird` | 2026-11-27 | Approved in review: "Okay good"; the drafted `lifecycle` renamed `executable` by card, for the target it writes |
| F3 | Verify, the build script, Prepare for production | All three to `delivery`; reverses S2 | 2026-11-27 | Approved in review: "Okay good." |
| F4 | Names | Each skill names what it owns; `architecture` keeps services, packages, targets, products and folders | 2026-11-27 | Approved in review: "Okay good" |
| F5 | Descriptions | As written in each `SKILL.md` | 2026-11-27 | Approved in review: "Good enough" |
| G1 | Checklists for grpc, persistence, security and testing | One each, for the task it's invoked for alone: Change a contract, Change the schema, Secure a process, Add tests; reverses C10's "no checklist of its own" | 2026-11-27 | Zaid, by card, after Tier 1's LLM rubric scored their instructions 3 to 6 of 10 |
| G2 | Trigger words in persistence's and temporal's descriptions | Scoped: "database, SQL or cache for a Swift service", "background job, or a retry that must outlive the process, in a Swift server" | 2026-11-27 | Zaid, by card, after the LLM security scan rated the bare words high |
| M1 | What a module is | | | |
| M2 | A module's public API; target names | | | |
| M3 | Packaging: supported layouts; the proposed one | | | |
| M4 | Access control | | | |
| M5 | Data; no transaction across modules | | | |
| M6 | Reactions between modules | | | |
| M7 | How clients reach the monolith | | | |
| M8 | Composition; Temporal namespaces | | | |
| M9 | Moving a module out | | | |
| M10 | Where it goes in the skill | | | |
| A1 | Authentication's scope | Users only; processes, logins and webhooks stay in architecture | 2026-11-27 |  |
| A2 | What comes back from 1.10.0 | Everything 1.10.0 removed about users; erasing a person's data stays out | 2026-11-27 |  |
| A3 | Policy values | Starting values the plan records: 15-minute access tokens, 5 failures in 15 minutes, bcrypt cost 12 | 2026-11-27 |  |
| A4 | Password hashing | bcrypt, through HummingbirdBcrypt, with the 72-byte limit | 2026-11-27 |  |
| A5 | Identity in each shape | Microservices only for now; the monolith is left for later | 2026-11-27 |  |
| A6 | Client SDKs | Server only | 2026-11-27 |  |
| A7 | Checklists | Add Identity (asking first whether other APIs verify the tokens), Add sign-in, Protect a route or an RPC, Rotate a signing key, Review authentication | 2026-11-27 | Zaid: the skill "should ask the user whether the api is going to be used by other apis so JWKS stuff is implemented" |
| A8 | Description | The draft, with "a JWK Set for other APIs"; architecture's drops "JWT auth" | 2026-11-27 |  |
| R1 | First version | `0.1.0`, with Phase 1d; the monolith and later phases release as minors after it | 2026-11-27 | Zaid: "manually release 0.1.0" |
| R2 | The old repository | | | |
| R3 | README order | | | |

---

## Sources

Read on 2026-11-27. Recheck them before Phase 0 if more than a few weeks have passed.

- Claude Code: [Plugins](https://code.claude.com/docs/en/plugins), [Plugins reference](https://code.claude.com/docs/en/plugins-reference), [Plugin marketplaces](https://code.claude.com/docs/en/plugin-marketplaces), [Plugin dependencies](https://code.claude.com/docs/en/plugin-dependencies), [Skills](https://code.claude.com/docs/en/skills)
- Claude platform: [Agent Skills overview](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview), [Skill authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices)
- Agent Skills: [Specification](https://agentskills.io/specification), [Best practices](https://agentskills.io/skill-creation/best-practices)
- Anthropic's repositories: [knowledge-work-plugins](https://github.com/anthropics/knowledge-work-plugins) (the `engineering` plugin), [skills](https://github.com/anthropics/skills) (including `skill-creator`), [claude-plugins-official](https://github.com/anthropics/claude-plugins-official)
- Today's skill: `swift-microservices-architect-skill` at `1.11.0` (`8aa4153`), and at `1.10.0` (`84f49a7`) for what Phase 3 brings back
