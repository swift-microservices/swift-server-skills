---
type: llm
focus: { source: file, path: PLAN.md }
weight: 2
---

PASS: Other modules and the HTTP layer reach a module only through a public API of protocols kept apart from its implementation, such as a separate Core target.

FAIL: Modules call each other's implementations or repositories, or the plan does not say how they call each other.

Judge only this point. Wording and formatting do not matter.
