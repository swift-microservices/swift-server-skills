# Project instructions

What a backend's own instruction files hold beside these skills: `CLAUDE.md` at its root, and a rule per module in `.claude/rules/`. The skills teach how a backend is built; these files say what is true of this one.

## Contents
- What goes where
- CLAUDE.md
- A module's rule
- Installing the plugin

## What goes where

| Place | Holds | Loads |
|---|---|---|
| These skills | How any backend is built | When a task matches one |
| `CLAUDE.md` | What every task needs: the commands, which skill a task starts with, how the owner works, the project's own choices | In every session |
| `.claude/rules/<module>.md` | What the module owns, and its business rules | When a file its `paths` match is opened |
| The code and its documentation | Everything a reader finds by opening the file | When it's read |

- A line earns its place by being true of this project alone and missing from the code. What a skill states is left to the skill.
- Where the project departs from a skill, the line states the project's way, and why.
- A fact has one home: a module's in its rule, what several modules share in `CLAUDE.md`.
- A change to a business rule changes its line in the same change. After the plugin is updated, delete the lines its skills now state.

## CLAUDE.md

Under 100 lines, since every session pays for it:

```markdown
# bookshelf-server

Bookshelf's backend: a modular monolith in one Swift package, built in alignment with
[swift-server-skills](https://github.com/swift-microservices/swift-server-skills). The `bookshelf` executable runs
`migrate`, `serve` and `worker run`.

## Skills and rules

- The `swift-server-skills` plugin teaches the architecture, the code style and how each library is used. If its skills
  aren't available, say so before changing code.
- `.claude/rules/` holds what each module owns and its business rules, and loads with the module's files.
- Where they differ, this file comes first, then the rules, then these skills, then any other skill.

Before changing code, load the skill the task starts with, by its full name (`swift-server-skills:architecture`), and
follow its checklist. Load another only when a step needs it.

| Task | Skill |
|---|---|
| A new module or operation, or a review of the backend | `architecture` |
| A change inside existing Swift code | `code-style` |
| A table, statement, index or migration | `persistence` |
| …, a row for each other skill the backend uses | |

In the skills' terms, `<Project>` is `Bookshelf`, and the modules are `Users`, `Identity`, `Catalog` and `Loans`.

## Commands

- `swift test --filter BorrowBookUseCaseTests`: one suite.
- The `delivery` skill's Verify, with `Bookshelf` for `check_boundaries.sh`, before calling a change done.

## Working with the owner

- Commit and push only when asked.
- …

## Bookshelf's own choices

- Prose is British (catalogue), identifiers American (`Catalog`).
- Copy the shape of `BorrowBook` for a use case and `LoanWorkflow` for a workflow.
```

- The table names each skill because an agent with many plugins sees some skills without their descriptions.
- The order of precedence is written down because an agent given two instructions that disagree may follow either.
- Working with the owner holds the user's own answers: ask for them, and write down only what they say.
- Where people also use Codex, this is `AGENTS.md`, and `CLAUDE.md` imports it with `@AGENTS.md`.

## A module's rule

A module with business rules of its own has a file, whose `paths` are its targets and their tests:

```markdown
---
paths:
  - "Sources/Loans*/**"
  - "Tests/Loans*/**"
---

# Loans

- Owns `loans`. What a book is belongs to `Catalog`.
- An overdue loan is returned before it's extended, so the next reader isn't kept waiting.
- Fines are settled at the desk, so no route takes a payment.
```

- A rule gives its reason where the code can't, so an agent can tell a decision from an accident.
- The rule for `Workflows` names each process that spans modules: its steps in order, and what a person settles by hand.
- The rule for `Gateway` names what released clients rely on: the paths, the shapes and the statuses that can't change.

## Installing the plugin

In Claude Code, from the repository's root:

```bash
claude plugin marketplace add swift-microservices/swift-server-skills
claude plugin install swift-server-skills@swift-server-skills --scope project
```

- This turns the plugin on in `.claude/settings.json`, which is committed. Each person who clones the repository runs both commands once, so its README holds them.
- `claude plugin list` names the version of each copy. A copy installed for the user is updated too, with `claude plugin update swift-server-skills@swift-server-skills`, since an older one may load in its place.
