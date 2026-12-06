# swift-server-skills

This repository is the `swift-server-skills` plugin and its marketplace. Agents read each skill's `skills/<name>/SKILL.md` and its `references/`; people read `README.md`. The plugin is the whole repository, and its only Claude Code manifest is its entry in `.claude-plugin/marketplace.json` (`"source": "./"`, `"strict": false`, with a `skills` list), so there is no `plugin.json`. It ships for Claude Code, for Codex (`.codex-plugin/plugin.json` and `.agents/plugins/marketplace.json`) and through the skills CLI.

Every change to a skill ends with [the checks](#after-every-change), repeated until they pass.

## What the skills are for

Fourteen skills, each owning one topic:

- `architecture` decides whether a Swift backend is microservices or a modular monolith, how it splits into services or modules and where each piece lives: the plan, the shared `<project>-core` and `<project>-protos` packages, each package's targets and what each may import, who owns what, building a feature the established way, the names and folders of services, packages, targets and products, and how Core reads: domain models, errors, repositories and their commands, ports, use cases and system use cases, transactions, authorization and how a use case logs.
- `code-style` decides how the Swift reads, in any server package or library, and nothing else.
- `persistence` decides how a service keeps its data in Postgres and Valkey: roles, row-level security and tenants, repositories and statements, pages, pools, migrations and short-lived values.
- `grpc` decides a service's gRPC surface: contracts, the services it implements, handlers and conversions, pages, status codes, interceptors, clients and transports.
- `events` decides the facts services publish and react to, through swift-events and its driver: choosing an event, its contract, the outbox, consumers, the driver and the worker.
- `temporal` decides how durable work runs on Temporal: workflows, activities, starting and reaching runs, changing a workflow, schedules and the worker.
- `hummingbird` decides the public HTTP API, on Hummingbird: the gateway's OpenAPI document, request contexts and tiers, controllers, errors, versions and upstream clients.
- `executable` decides how the executable runs: its commands, the composition root each runs and its sections, the `ServiceGroup` and graceful shutdown.
- `configuration` decides how a process reads its configuration: providers, the defaults a deployment overrides, readers and keys.
- `observability` decides what a process reports about itself: logging, metrics and traces across every hop, and health.
- `testing` decides how each package is tested: its test targets, what each proves and over what, and its mocks.
- `security` decides what each hop between processes proves and how: the trust model, mutual TLS, certificates and their reloading, and secrets as files.
- `delivery` decides how each package is verified and tested in CI, released, built into an image and deployed: Verify, the gate, the CI workflows, the deployment contract, each platform's deploy and preparing for production.
- `authentication` decides how users are known and admitted: accounts, sessions, tokens and their signing keys, the JWK Set, passwords, reset codes, attempt limits and authorization in layers.

What all of them state:

- Architecture, shapes, rules and the code style, with small examples, and the short details their own choices force, such as `@concurrent` on a library's `next` under `NonisolatedNonsendingByDefault`, or the keys swift-temporal-sdk's readers require. How one app's feature behaves, recovers or is operated, such as a sweep, a runbook, an alert, a retention purge or a provider's webhooks, is that app's and stays out, and so does a library's API detail no choice depends on, which the library's documentation and source hold.
- No skill names, invokes, installs or reads a skill outside this plugin.
- Out of scope until decided: setting up the deployment platform and its servers, compose files, networks and VPNs, the edge proxy, certificate issuance and renewal, observability backends, backups and point-in-time recovery, object storage, client SDKs and frontends.

## Skill best practices

These come from Anthropic's [skill authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices), [skills in Claude Code](https://code.claude.com/docs/en/skills), [plugins](https://code.claude.com/docs/en/plugins) and their [reference](https://code.claude.com/docs/en/plugins-reference), the [Agent Skills overview](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview), the [Agent Skills specification](https://agentskills.io/specification) and its [authoring guides](https://agentskills.io/skill-creation/best-practices), Anthropic's [skills repository](https://github.com/anthropics/skills) for the plugin's layout, and the skill-creator skill for writing a skill, as these skills apply them, with [Codex's skills](https://learn.chatgpt.com/docs/build-skills) for what Codex reads and NVIDIA's [SkillEvaluator](https://docs.nvidia.com/skills/skillevaluator/) for the Tier 1 and Tier 2 checks a skill passes before it's published. The guidance changes, so recheck the sources before changing a skill's structure or frontmatter.

**How Claude loads a skill**, in three stages, each with its own limit:

1. **The listing.** Every session lists each installed skill's `name` and `description` on every turn, and Claude decides from them alone whether to invoke the skill; a plugin's skills are listed as `swift-server-skills:<name>`. Claude Code cuts an entry's text at 1,536 characters, and when the listing outgrows its budget, 1% of the model's context window, it keeps every name but drops descriptions, starting with the skills invoked least. Codex fits its listing in 2% of the context window, or 8,000 characters when the window is unknown, by shortening descriptions first, so a description's opening carries its triggers.
2. **Invocation.** The `SKILL.md` body enters the conversation as one message and stays on every later turn, so each line is a recurring cost; Claude Code doesn't re-read it, so its guidance reads as standing instructions. The specification recommends under 500 lines and 5,000 tokens. After compaction Claude Code re-attaches the first 5,000 tokens of each invoked skill, within 25,000 tokens shared by every skill invoked, the most recent first, so a task that loads several of these skills keeps each whole only while every `SKILL.md` stays under 5,000 tokens, and keeps only the skills it loaded last. Codex re-attaches none. So a task loads each sibling at the line that needs it, and loads the current line's skills again after compaction.
3. **References.** A file in `references/` loads only when `SKILL.md` sends Claude to it. A file reached from another reference may be read in part, such as its first 100 lines.

**Frontmatter**

- Only `name` and `description`, in YAML that parses. The author, license, version and keywords live once, in the marketplace's plugin entry, which Codex's `plugin.json` repeats. The specification's other keys aren't needed, and Claude Code's own keys, such as `when_to_use`, `paths` or `argument-hint`, are refused when a skill is uploaded to claude.ai or the Claude API, and by the specification's validator, `skills-ref validate`.
- `name` is the folder's name and the skill's topic as a bare noun (`architecture`, `code-style`): at most 64 characters of lowercase letters, digits and single hyphens, neither first nor last, without `anthropic` or `claude`. Claude Code shows it as `/swift-server-skills:<name>`. A flat install, through the skills CLI or Codex, puts it beside other skills of the same name, such as Engineering's `architecture`; that collision is accepted.
- `description` is at most 800 characters, under the specification's 1,024, since the listing is paid on every turn. It's in the third person, with no angle brackets or XML tags. It says what the skill does in one short sentence, then when to use it in the words users type, starting with "Use when" inside the first 60 characters, since some harnesses list only that much, then the stack it builds on, then what it isn't for, and ends by claiming the tasks where the user doesn't name the topic. It claims only its own skill's tasks: no two descriptions name the same task.

**Structure**

- Each skill has a folder in `skills/`, named for it and listed in the marketplace entry's `skills`. Its folder holds only what agents read and run: `SKILL.md`, `references/`, `scripts/` for deterministic checks, and `agents/openai.yaml`, Codex's display name for the skill. Everything for people, such as the README, this file, `.github/` and the license, stays outside the skills.
- `SKILL.md` holds what every task needs, the most important first, since compaction keeps the start. Its sections are: Purpose, Examples, the skill's own topic sections (in `architecture`: the shape, a service's package with its hard rules, who owns what), Troubleshooting (the gotchas), Prerequisites, Available Scripts (a table of `| Script | Purpose | Arguments |`), Limitations, References and Instructions (how to copy a checklist, when its siblings load, how a line that runs another skill's checklist runs, reloading after compaction, and a table of each task's checklist in `references/checklists.md`, where each checklist is under its own `##` heading). Purpose, Examples, Troubleshooting, Prerequisites, Available Scripts, Limitations and Instructions are the headings SkillEvaluator's quality check looks for. Every skill has a checklist for the task it's invoked for alone, and its Instructions say which siblings' checklists name it too. Every `SKILL.md` stays under 5,000 tokens, and the skills one checklist line loads, its own skill's, the ones Verify names and the ones the line names, stay under 25,000 together, so compaction keeps each of them whole; the checklists live in a reference because a task needs only its own.
- The plugin's subagents are in `agents/`, listed in the marketplace entry's `agents`, for Claude Code only, since a Codex plugin can't ship one: `builder` runs one line of a chain in a fresh context, `reviewer` checks that line's work or one line of Review a backend, and `researcher` runs one open choice's search for the established way. Each preloads this plugin's skills by their full name, `swift-server-skills:<name>`, so no user's skill of the same name stands in; without subagents, the line runs in the session.
- A skill whose technology opens connections keeps them in `references/transport.md`: how its clients and servers are built from configuration, what each presents, pools and timeouts, its keys and lifecycle. What every connection shares, the trust model, mutual TLS, certificates and secrets, is the `security` skill's, which each `transport.md` names.
- `SKILL.md` states what holds for both architectures, and a rule on a service holds for a module. What holds for only one, when it fills a section or more, lives in that skill's `references/microservices.md` or `references/monolith.md`, each in its References table, so a task reads only its architecture's; a one-line difference stays a line in the reference of its topic.
- What every task of a skill needs lives in its `SKILL.md`; detail that only some tasks need lives in `references/`, one topic per file, named for its topic and never for the skill (`dokploy.md`, `postgres.md`, not `delivery.md`). Every reference is in its `SKILL.md`'s References table, saying when to read it, so none is reachable only through another: references stay one level deep.
- A script in `scripts/` is run, never read: `SKILL.md` gives its command and arguments, and only its output enters the context. It runs on macOS's bash 3.2 and on Linux, takes no interactive input, prints each failure under the rule it breaks, and a change to one is tried on a package that passes and one that fails.
- A one-off command a skill gives an agent pins a released version, such as `npx skills@1.9.0 add`, as the specification's [guide to scripts](https://agentskills.io/skill-creation/using-scripts) asks; SkillSpector reports an unpinned one as a rug-pull risk.
- A reference over 100 lines starts with a `## Contents` list of its `##` sections.
- Links are relative, with forward slashes and GitHub heading anchors, and stay inside their own skill's folder; renaming a heading means updating every link to it.

**Content**

- Only what Claude doesn't already know: a placement, an ownership rule, a shape, a style rule, a gotcha, or a reason that guides judgment. Cut explanations of Swift, SPM, Postgres or a library's basics.
- One home per rule, across the whole plugin. A rule lives in one reference of one skill; that skill's `SKILL.md` carries at most one line for it (a hard rule, an ownership row, a style point, a gotcha, a prerequisite, a script's row or a limitation) and its checklists at most one item, plus `code-style`'s two examples, the error mapping and build, then call, and a checklist item may name a rule without restating it; other references link to it instead of restating it. Each skill names what it owns in a Naming section of its own, and `architecture`'s `conventions.md` holds only the names of services, packages, targets and products, and where files go. A rule stated twice drifts apart and costs tokens twice.
- One home per example, too. Code shown in one reference is linked from the others: the composition root holds the transports, the gateway's root its upstream clients.
- A skill reaches a sibling by name, never by a link. Where a task reaches a sibling's topic, the skill names it in bold at the line where that topic begins, such as "Every Swift file follows the **code-style** skill; load it before writing or reviewing Swift", and says what it leaves to it. Each skill installs and works alone, says which siblings it assumes, and never restates their rules.
- `SKILL.md`'s Troubleshooting holds the gotchas: mistakes that compile and then fail only at run time or silently, such as a component left out of the `ServiceGroup` or a nondeterministic workflow; a mistake the build catches is stated once, in its shape's reference. An environment fact that stops a build or test from running is a prerequisite.
- One term per concept, no time-sensitive statements, concrete examples, and one default rather than a menu of options.
- A checklist is what the agent copies into its response before a task's first item, ticks as it goes and ends the final response with. One that changes code ends in `delivery`'s `Verify`, the one build, test and script run those checklists share, repeated until all pass; a review runs the build and the tests and reports the results. Each skill's checklists are in its `references/checklists.md`, which its Instructions route to, and are called checklists, so "workflow" means only a Temporal workflow or a CI workflow.
- A task that spans skills is a chain: a line that hands a step to a sibling reads `Run the <skill> skill's <Checklist>`, so no checklist loads every skill at once. The sibling's checklist is copied in under that line and leaves its Verify to the chain's last line.

## What a change must respect

- State the rule, then a short reason when the reason guides judgment in cases the rule doesn't cover, never one that narrates how a library or tool works.
- Examples come from Bookshelf, the lending library in `architecture`'s `SKILL.md`, in every skill, and each idea is shown where it fits best:
  - a service with the most targets, a tenant table, a workflow and calls to other services: Loans
  - a service with no tenant table and an internal contract another service calls: Catalog
  - the one token issuer, which owns the organizations and who belongs to each, Valkey, and a provider target for hashing: Identity
  - a use case's five files and body: `BorrowBook`; an administrators' use case: `ListAllLoans`
  - a workflow, its activities and options: `LoanWorkflow`, `LoanActivities`
  - a system use case, and the same effect for administrators: `MarkLoanOverdue`, `MarkLoanOverdueByAdministrator`
  - an organization tenant and a role held at one: a branch, its librarians, `ListBranchLoans`
  - a use case that reaches a run: `ExtendLoan`, which signals `LoanWorkflow`
  - the gateway: `BookshelfAPI`, `LoanController`, the request contexts, `ErrorMiddleware`
  - an internal service: Catalog's `BookInternalService`; paged lists: `ListAllLoans` by key, `ListLoans` by page number
  - access tokens and their key files: Identity's `jwt.privateKeyPath`, every verifier's `jwt.publicKeyPath`, `JWTIssuer(privateKey:)`, `JWTAuthenticator(publicKeys:)`
  - CI/CD: `bookshelf-core` for a library's CI workflows, Loans for a service's
  - a schedule's names: Loans' `loans-send-due-reminders`, `SendDueRemindersWorkflow`
  - a modular monolith: Bookshelf as one package, `bookshelf`, with the executable `Bookshelf`, `bookshelf serve`, `bookshelf worker run` and `bookshelf migrate`, and `InProcessCatalogClient` in `LoansClients` for direct calls
  - events: Loans' `LoanEvent`, its outbox, `PublishLoanEventsUseCase` and the encoding `Event+LoanEvent.swift`; Catalog's `LoanEventHandler` over `RecordBookBorrow`, which counts borrows

  Reuse these, and add an example only when none of them can show a new idea. Never bring in names, services, endpoints or details from the systems the skills are used on; write the rule they illustrate instead.
- Code shows a shape a skill prescribes: a use case's files and its body, a handler, a scope, a workflow's `run`, a composition root's sections, a reader. It isn't an implementation to copy: no helper functions, no test code, no internals of a library, and a method body appears only where the body is the shape. Elide the rest with `…`.
- Examples stay simple and pleasant to read, for people as much as agents. An example handles what most production backends meet; a rare edge case that would make it harder to read than the idea it teaches gets a line of prose in its reference, or nothing. Prefer cutting a rule to adding code for it.
- The stack is fixed: Hummingbird for HTTP, grpc-swift-2 and its siblings for RPC, swift-temporal-sdk, valkey-swift, swift-events over swift-kafka-client or valkey-swift, PostgresNIO with the swift-microservices libraries, swift-configuration, swift-service-lifecycle, swift-argument-parser; for CI, GitHub Actions CI workflows that call only swift-microservices/ci, which builds on swiftlang/github-workflows and Apple's workflows, and which another CI host reproduces with the build script and the same checks. A managed service that speaks a stack member's protocol keeps the stack. No other HTTP framework is named, and no invented infrastructure (DI containers, buses, generic repositories) is added.
- The platform is the plan's answer, with no default, and so are the servers' CPU architectures, the image registry, the CI host and the events' driver, which a modular monolith with no outside consumer has in process. `delivery`'s `SKILL.md` holds what every platform meets, the deployment contract; each platform the skill supports has its own `references/<platform>.md` for its deploy jobs, secrets and settings, Dokploy's `dokploy.md` the only one. Outside its reference, a platform is named only in a link to that reference and in `delivery`'s description.
- CI/CD guidance states what a repository declares (its files, inputs, secrets and settings) and what its code must pass (the flags, checks and toolchains the CI pipelines apply, so an agent can reproduce them). How swift-microservices/ci implements them is that repository's documentation, not the skills'.
- The code style is `code-style`'s; every example in every skill follows it, and a change never weakens it.
- Describe the current design only, with no dates, old names, renames, migrations of the skills or history. A library's version appears only in `Package.swift` lower bounds and the stack reference.
- One term per concept, from this list, with no synonyms: service, module (a service's counterpart in a modular monolith, never a Swift module, which is a target), `<project>-core`, capability, area, use case, system use case, repository, command, port, scope, database role, tenant database, tenant table, organization tenant, audience, contract, `XService`, `XInternalService`, adapter target, composition root, the gateway, tier, workflow, activity, activity container, worker, event (a fact on a topic), topic, driver (the broker behind swift-events, Kafka or Valkey), outbox, relay, event handler, page (by page number or by key), mock, package kind (public library, system library, service), CI workflow, CI pipeline (`library.yml`, `service.yml`), the gate (the checks every change passes), image, platform (where an environment runs a service's image, such as Dokploy), the deployment contract.
- A new rule mustn't contradict an existing one in any skill. When it replaces one, change every place the old rule appears.
- Voice: a rule is a plain declarative sentence in the present tense ("A use case maps every error to one of its own cases before it leaves Core"); a checklist line or a step is an instruction ("Map every error the use case catches to one of its cases"). Lists over paragraphs, no "you", no all-caps emphasis, no hedging.

## Making a change

1. Decide whether it belongs, and in which skill: microservices or a modular monolith, the split into services or modules, packages, targets, ownership, placement and Core's models, ports and use cases go to `architecture`, how code reads to `code-style`, Postgres and Valkey to `persistence`, contracts and handlers to `grpc`, events and their driver to `events`, workflows to `temporal`, the public HTTP API to `hummingbird`, the executable's commands, roots and `ServiceGroup` to `executable`, configuration to `configuration`, logging, tracing and health to `observability`, tests and mocks to `testing`, TLS, certificates and secrets to `security`, shipping to `delivery`, users and their tokens to `authentication`; one system's detail stays out.
2. Find every place the rule or name appears: `grep -rn "<term>" README.md CLAUDE.md .claude-plugin .codex-plugin .agents skills .github/scripts`.
3. Edit the rule's home first, then its line in its skill's `SKILL.md`, then that skill's `conventions.md`, then `README.md` when what a skill covers changes. A skill's description lives only in its `SKILL.md`. Keep the plugin's description, version, author, license and keywords identical in the marketplace's entry in `.claude-plugin/marketplace.json` and in `.codex-plugin/plugin.json`.
4. Run [the checks](#after-every-change).

A new reference file gets a lowercase name for its topic, never its skill's own name, `<platform>.md` for a platform in `delivery`, a Contents list once it passes 100 lines, a row in its skill's References table, and a line in the layout in `README.md`. A new skill is written with the skill-creator skill, gets a folder in `skills/` named for its topic, a line in the marketplace entry's `skills`, `agents/openai.yaml`, `references/checklists.md`, a row in `README.md` and its own SkillSpector baseline.

## After every change

1. `python3 .github/scripts/check_skill.py` passes. For each skill it checks:
   - the frontmatter's keys, `name` and `description`, against the limits above
   - `SKILL.md`'s lines and estimated tokens, at 2.7 characters a token over the whole file, the low end of what Claude's tokenizer measured on these skills, where SkillEvaluator's 4 undercounts
   - that every reference is in its `SKILL.md`'s References table and `README.md`'s layout, with a Contents list past 100 lines
   - every link and anchor, and that no link leaves its skill's folder
   - that its Instructions route to each checklist in its `references/checklists.md`, and the references and scripts its checklists name
   - that the skills each checklist line loads, its own skill, the ones Verify names and the ones the line names, total under 25,000 estimated tokens of `SKILL.md`, and that each `Run the <skill> skill's <Checklist>` names a checklist that skill has
   - that every `npx`, `bunx` or `uvx` command in the skills and `README.md` pins a version
   - that no Swift example builds a value inside an argument or declares a variable before a `do` for its catches to fill
   - that it has `agents/openai.yaml`

   Across the plugin it checks that no two descriptions claim the same task, that the marketplace entry lists exactly the skills in `skills/` and the subagents in `agents/`, that each subagent is in `README.md`'s layout and preloads this plugin's skills by their full name, that the entry and Codex's `plugin.json` agree, that there is no `plugin.json` beside the marketplace, and that both marketplaces list the plugin from the repository's root. It runs skill-creator's `quick_validate.py` on each skill when `QUICK_VALIDATE` names it, which CI downloads at a pinned commit, and `claude plugin validate --strict` on the marketplace.
2. SkillEvaluator's Tier 1 passes for each skill, with SkillSpector's reviewed exceptions in `.github/skillspector/<skill>.yaml`, kept outside the skills so a skill can't waive its own findings. A new security finding is fixed, or reviewed and added to the baseline as a rule matching one phrase in one file. Run it on a clean checkout, such as one from `git worktree add --detach`, since an ignored file such as `.DS_Store` leaves SkillSpector's scan incomplete:

   ```
   uv tool install 'skillevaluator[tier2]'
   skillevaluator tier1 skills/<skill> --no-llm --skillspector-baseline .github/skillspector/<skill>.yaml -o /tmp/skillevaluator
   ```

   The advisories this file's rules decide stay: a description past the quality check's 200 characters, links between references, which all sit in their `SKILL.md`'s References table, the `run_script` call of a harness these skills don't ship for, the emoji in the semver labels, whose names the label check matches exactly, and OpenClaw's read cap under 100,000 tokens of context.

3. SkillEvaluator's Tier 2 passes for each skill, with no cluster judged `DUPLICATE`, within the skill or against its siblings: a rule repeated anywhere in the plugin moves to its one home. It embeds the skills through NVIDIA's API with `nvidia/nemotron-3.5-embed-1b`, so it needs a key from [build.nvidia.com](https://build.nvidia.com). NVIDIA's content screen refuses some harmless text, such as any `metadata:`, so Tier 2 runs through `.github/scripts/skillevaluator_tier2.py`, which embeds a refused chunk piece by piece and prints each one it approximated. Build a catalog of the plugin's skills, then check each skill against it:

   ```
   export SKILL_EVAL_EMBEDDING_PROVIDER=nv_build SKILL_EVAL_EMBEDDING_MODEL=nvidia/nemotron-3.5-embed-1b NVIDIA_API_KEY=<key>
   tier2="$(uv tool dir)/skillevaluator/bin/python -I .github/scripts/skillevaluator_tier2.py tier2"
   $tier2 similarity-check skills --type skill --full-body --save-catalog /tmp/swift-server-skills.json
   $tier2 skills/<skill> --catalog /tmp/swift-server-skills.json --full-body -o /tmp/skillevaluator
   ```

4. Review the diff for what no script checks:

   ```
   - [ ] Each rule has one home in one skill: its SKILL.md carries at most one line for it, and other files link to it
   - [ ] A sibling is named, never restated or linked
   - [ ] Nothing explains what Claude already knows
   - [ ] Examples are Bookshelf's and follow the code style
   - [ ] Terms are the ones this file lists, with no dates, history or old names
   - [ ] README.md still describes what each skill covers
   ```

## Evals

`evals/` holds the plugin's behavioural tests, in the layout `claude plugin eval` reads: three end-to-end cases, the same three the single skill this plugin replaces was tested with, so the two compare on one set. Planning a clinic booking backend reaches `architecture`; adding a paged list for a branch's librarians crosses `architecture`, `grpc`, `persistence`, `hummingbird`, `testing` and `delivery`; reviewing a seeded Loans package crosses `architecture`, `code-style`, `executable`, `security` and `temporal`. Each case's `llm` graders state the rules a good answer follows, and its `tool_used` graders check that the task loads each skill it hands over to.

- The suite stays small: a new case replaces one, and needs a gap a run without the plugin shows.
- Runs are paid, so they run only when asked, once per case, on Sonnet at high effort, with no baseline arm.
- An `llm` grader with `focus: trace` sees only a run's first and last 12 messages. A grader of code the run writes reads its file, `{ source: file, path: … }`, which is why the operation case names its operation, or matches the whole trace with a `regex`; a grader of the answer reads `last_message`; `trace` is left for the plan, whose file has no fixed path. The judge is Sonnet.
- A grader of a sibling skill is `tool_used: Skill` with an `input_match`, like the case's own skill's: a skill a `builder` or `reviewer` loads reaches the trace and counts.
- A `tool_used` grader's `min` defaults to 1, so one that asserts a tool is never called sets `min: 0` beside `max: 0`; a `regex` grader asserts absence with `match: not_contains`.
- `claude plugin eval` resolves a plugin by its `plugin.json`, which this repository has none of, so the suite runs on a copy that adds one from the marketplace entry, outside the repository:

  ```
  copy=$(mktemp -d) && rsync -a --exclude .git --exclude .build ./ "$copy/"
  python3 -c "import json;m=json.load(open('$copy/.claude-plugin/marketplace.json'))['plugins'][0];json.dump({k:m[k] for k in ['name','version','description','author','repository','license','keywords','agents']},open('$copy/.claude-plugin/plugin.json','w'))"
  cd "$copy" && CLAUDE_CODE_EFFORT_LEVEL=high claude plugin eval . --model sonnet --judge-model sonnet --runs 1 --ablation none --scaffold --trust-plugin --no-publish -j 3 --allow-tools Bash Write Edit WebFetch WebSearch
  ```

## Pull requests and releases

- Every change reaches `main` through a pull request from its own branch, carrying exactly one semver label; the PR label workflow refuses one without. The label says what the change does to agents following the skills:

  | Label | When |
  |---|---|
  | `⚠️ semver/major` | A rule or shape changes so that code following a skill no longer conforms, such as a renamed target or a reversed rule |
  | `🆕 semver/minor` | New guidance that contradicts none: a skill, a shape, a rule, a gotcha, a reference |
  | `🔨 semver/patch` | A correction, clearer wording or a better example, with no rule changed |
  | `semver/none` | Nothing a skill says changes: the README, this file, CI, `.github/scripts` |

- Until the plugin reaches 1.0.0, a change the table calls major is labeled `🆕 semver/minor`, and `⚠️ semver/major` is never proposed.

- The Validate workflow runs `.github/scripts/check_skill.py` on every pull request and push to `main`, with skill-creator's `quick_validate.py` and Claude Code installed.
- Dependabot checks the workflows' pinned actions weekly and opens a pull request labeled `semver/none` for each update. The Claude Code version the workflows install, and the commit of `quick_validate.py` they download, are shell commands Dependabot doesn't read, so they're raised by hand.
- A release is the Release workflow, run by hand on `main`. It takes the next version from the labels merged since the last release, writes it to the two version fields (the marketplace's plugin entry in `.claude-plugin/marketplace.json`, and `.codex-plugin/plugin.json`), commits, tags and publishes the notes. The first release and every major release are cut by hand: the pull request writes the version to both fields, and the tag and release are created on `main` once it merges. Nothing else changes a version.
- Commit, push or open a pull request only when asked. A subject line names the guidance in the imperative, such as "Run tenant use cases on the service role", not the files touched.
