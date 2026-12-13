---
type: llm
focus: { source: file, path: bookshelf-server/REVIEW.md }
weight: 2
---

PASS: Says CloseAccountUseCase, or Loans, should not delete another module's user itself, and moves the sequence to a workflow or durable process outside both modules.

FAIL: Does not report it, or its fix stays inside one module, such as reordering the writes, a shared transaction, an outbox or a retry.

Judge only this point. Wording and formatting do not matter.
