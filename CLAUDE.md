# swift-server-skills

The `swift-server-skills` plugin and its marketplace: twelve skills that teach agents to build Swift server backends as modular monoliths. Agents read `skills/<name>/SKILL.md` and its `references/`; people read `README.md`. It ships for Claude Code, for Codex and through the skills CLI.

Every change to a skill ends with [the checks](#after-every-change), repeated until they pass.

## What the skills teach

One shape: one package, one executable and one image, with a module per area of the business.

- A module's use case protocols, in `XCore`, are its public API. `X` implements them, and adapters such as `XPostgres` sit behind `X`'s protocols.
- A process that writes into several modules is a workflow in `Workflows`, the layer above them.
- The stack is Hummingbird, PostgresNIO with the swift-microservices libraries, swift-temporal-sdk, swift-configuration, swift-service-lifecycle, swift-otel and, for caches and counters, valkey-swift.

The reference is the owner's production backend, a private repository the owner names: its `CLAUDE.md`, its `.claude/rules` and its code. A rule here agrees with it, and an API shown here is checked against its library's source at the release that backend resolves. Its names, code and domain rules stay out of this repository: write the rule they illustrate, in Bookshelf's terms.

| Skill | Owns |
|---|---|
| `architecture` | Modules, targets, names and folders, the plan, `Package.swift`, use cases, models, policies, repository protocols, ports, a backend's own `CLAUDE.md` and rules |
| `code-style` | How any Swift reads |
| `persistence` | Roles, row-level security, statements, repositories, migrations, indexes, Valkey |
| `temporal` | Workflows, activities, starting and reaching runs, the worker, schedules |
| `hummingbird` | The HTTP API |
| `executable` | Commands, composition roots, the `ServiceGroup` |
| `configuration` | Settings, defaults, keys, readers |
| `observability` | Logs, metrics, traces, health |
| `testing` | What tests prove and over what, stubs, fixtures |
| `security` | Connections, certificates, which process holds which secret |
| `delivery` | Verify, CI, the image, deployments |
| `authentication` | Sign-in, sessions, tokens, passwords |

## Writing a skill

**Content**

- State the preferred shape and stop. A mistake is named only under Gotchas, and only one that compiles, or that agents really make.
- Only what Claude doesn't already know: a placement, an ownership rule, a shape, a gotcha, or a reason that guides judgment. No explanation of Swift, SQL or a library's basics, and no workaround for a library's bug.
- The simplest shape that covers the common case, one default rather than a menu. Prefer cutting a rule to adding one.
- One home per rule and per example across the plugin. Other files link to it, or name the sibling skill in bold.
- Plain declarative sentences in the present tense; checklist lines are instructions. One term per concept. The current design only: no dates, history or old names.

**Examples**

- Bookshelf, the lending library in `architecture`'s `SKILL.md`: `Users`, `Identity`, `Catalog`, `Loans`, `Workflows`, `Gateway`. `BorrowBook` is the use case, `LoanWorkflow` a module's own workflow, `AccountDeletionWorkflow` one that spans modules, `PasswordResetWorkflow` one that waits for a person.
- Code shows a shape and elides the rest with `…`. It follows the `code-style` skill, and shows its imports where an access level on one matters, since agents copy what they see.

**Structure**

- Frontmatter holds only `name`, the folder's name, and `description`: third person, at most 700 characters, "Use when" within the first 60, the words users type, then the stack, then what it isn't for. No two descriptions claim the same task.
- `SKILL.md` stays under 5,000 tokens, what compaction keeps of it, with the most important first: Instructions, the topic's sections, Examples, Checklists, Available Scripts when it has any, Gotchas, References. Aim for 2,500.
- A checklist is a `###` under Checklists, in a fence. One that changes code ends with the `delivery` skill's Verify. A line that hands a step to a sibling reads `Run the <skill> skill's <Checklist>`, so a task loads each skill only when it needs it.
- Detail only some tasks need is in `references/`, a file per topic, each in its `SKILL.md`'s References table and under 5,000 tokens, with a Contents list past 100 lines. Links stay inside the skill.
- `scripts/` holds deterministic checks for macOS's bash 3.2 and Linux. `SKILL.md` gives the command; its output is all that enters the context.

**Subagents**

`agents/` holds `builder`, `reviewer` and `researcher`, for Claude Code. At most four run at once, whatever the task: one builder at a time, a reviewer for each of Review a backend's four areas, and a researcher per open choice. None starts another.

## Making a change

1. Find the rule's home in the table above, and every place it appears: `grep -rn "<term>" skills agents README.md .github/scripts`.
2. Edit the home first, then what links to it, then `README.md` when what a skill covers changes.
3. A change to `check_boundaries.sh` or `check_style.sh` is tried on the reference backend and on `evals/fixtures/bookshelf-server`, which pass, and on code with violations planted.
4. A new skill or reference joins the marketplace entry, `README.md`'s layout and, for a skill, `agents/openai.yaml` and `.github/skillspector/<skill>.yaml`.
5. The description, version, author, license and keywords are identical in `.claude-plugin/marketplace.json` and `.codex-plugin/plugin.json`. The marketplace entry is the plugin's only Claude Code manifest.

## After every change

1. **The check script.** `python3 .github/scripts/check_skill.py` checks frontmatter, sizes, links, checklists, examples, subagents and manifests, and that no file names a shape the skills no longer teach. CI runs it with skill-creator's `quick_validate.py`, named by `QUICK_VALIDATE`.
2. **SkillEvaluator's Tier 1**, for each skill, on a copy without `.DS_Store` files. A security finding is reworded away, or reviewed into that skill's baseline.

   ```
   uv tool install 'skillevaluator[tier2]==1.5.0'
   skillevaluator tier1 skills/<skill> --no-llm --skillspector-baseline .github/skillspector/<skill>.yaml -o /tmp/skillevaluator
   ```

3. **SkillEvaluator's Tier 2**, for each skill, with no cluster judged `DUPLICATE`. It needs `NVIDIA_API_KEY`.

   ```
   export SKILL_EVAL_EMBEDDING_PROVIDER=nv_build SKILL_EVAL_EMBEDDING_MODEL=nvidia/nemotron-3.5-embed-1b
   tier2="$(uv tool dir)/skillevaluator/bin/python -I .github/scripts/skillevaluator_tier2.py tier2"
   $tier2 similarity-check skills --type skill --full-body --save-catalog /tmp/swift-server-skills.json
   $tier2 skills/<skill> --catalog /tmp/swift-server-skills.json --full-body -o /tmp/skillevaluator
   ```

4. **The diff**, for what no script sees:

   ```
   - [ ] Each rule has one home, and states what to do
   - [ ] It agrees with the reference backend, and each API with its library's source
   - [ ] Examples are Bookshelf's, compile as shown, and follow the code style
   - [ ] README.md still describes what each skill covers
   ```

## Evals

`evals/` is the plugin's behavioural suite, in the layout `claude plugin eval` reads. Runs are paid, so ask first, and run the checks above before them.

| Cases | Show | Run |
|---|---|---|
| `plans-…`, `deletes-…`, `reviews-…` | What the plugin adds to a plan, a process across modules, and a review with planted faults | With and without the plugin |
| `triggers-<skill>` | A request that never names the skill loads it | With the plugin |
| `ignores-…` | A near miss loads none | With the plugin |

- A case earns its place by a gap that a run without the plugin shows, or a description it guards. A grader both arms always pass is dropped or made harder.
- Grade what was produced, one point per grader. Use a `regex` on a file or on the text of a write; keep `llm` for short answers, with a PASS and a FAIL condition. `tool_used: Skill` says whether a skill fired, never whether the work is right.
- Graders see only files written with Write and Edit, so a case that grades code takes Bash away.
- A long answer is graded from a file the prompt asks for: the last message can be a short follow-up to a late subagent.
- Read the transcripts before believing a score, and fix the grader first when they disagree. A grader is tried on a right and a wrong answer before a paid run.
- A prompt reads as a person would type it, with a true premise, and never names the skill.
- `evals/fixtures/` holds `bookshelf-server`, which builds, and an overlay per case that changes it.
- No grader can compile code: build what the deletion case wrote, from the folder `--keep-temp` keeps, and run its tests.

`claude plugin eval` finds a plugin by its `plugin.json`, so the suite runs on a copy that adds one. One case at a time (`-j 1`) keeps to four subagents:

```
copy=$(mktemp -d) && rsync -a --exclude .git --exclude .build --exclude .DS_Store ./ "$copy/"
python3 -c "import json;m=json.load(open('$copy/.claude-plugin/marketplace.json'))['plugins'][0];json.dump({k:m[k] for k in ['name','version','description','author','repository','license','keywords','agents']},open('$copy/.claude-plugin/plugin.json','w'))"
cd "$copy"
claude plugin eval . --tag trigger --model sonnet --runs 3 --ablation none --scaffold --trust-plugin --no-publish -j 1 --max-cost-usd 8
claude plugin eval . --tag behaviour --model sonnet --judge-model sonnet --runs 3 --ablation with-without --scaffold --trust-plugin --no-publish --keep-temp -j 1 --max-cost-usd 30 --allow-tools Bash Write Edit
```

## Pull requests and releases

- Commit, push or open a pull request only when asked. A subject line names the guidance in the imperative, such as "Run tenant use cases on the service role".
- Every change reaches `main` through a pull request with exactly one semver label, by what it does to agents following the skills. Until 1.0.0, a major change is labeled minor.

  | Label | When |
  |---|---|
  | `⚠️ semver/major` | Code that follows a skill no longer conforms |
  | `🆕 semver/minor` | New guidance that contradicts none |
  | `🔨 semver/patch` | A correction, clearer wording or a better example |
  | `semver/none` | Nothing a skill says changes |

- A release is the Release workflow, run by hand on `main`: it takes the version from the merged labels, writes it to both manifests, tags and publishes.
- Dependabot moves the workflows' pinned actions. The pinned Claude Code version and `quick_validate.py` commit are raised by hand.
