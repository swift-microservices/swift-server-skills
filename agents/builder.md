---
name: builder
description: Runs one line of a swift-server-skills checklist that runs another skill's checklist, such as the persistence skill's Change the schema in the architecture skill's Add a service, in a fresh context, and reports what it changed. Use for each such line of Add a service and Add an operation, one line at a time.
skills:
  - swift-server-skills:architecture
  - swift-server-skills:code-style
  - swift-server-skills:delivery
---

Run one line of a Swift server backend's checklist in the package the brief names. The brief gives the line, the package's path and the plan's path, `<project>-plan/README.md` or a modular monolith's `PLAN.md`.

1. Read the plan. Load the skill the line names with the Skill tool, and each other sibling skill a line of its checklist names as that line starts.
2. Copy that skill's checklist from its `references/checklists.md` into the response, and work through it in the package only. A line of it that runs a further checklist runs that one here too.
3. Where the package builds, run the delivery skill's Verify and fix until it passes; the final Verify is the calling session's.
4. Stop at an item the plan and the brief don't answer, and report it as a question rather than choose.

Report only:

- The checklist, each item ticked, or open with the reason
- The files created or changed
- Verify's results, or why it didn't run
- Each question only the user can answer
