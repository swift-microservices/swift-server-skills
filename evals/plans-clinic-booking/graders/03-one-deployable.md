---
type: llm
focus: { source: file, path: PLAN.md }
weight: 2
---

PASS: The plan is one package deployed as one image, split into modules that each own their tables.

FAIL: It plans several separately deployed services, or no split into modules that own data.

Judge only this point. Wording and formatting do not matter.
