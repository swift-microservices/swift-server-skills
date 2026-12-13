---
type: llm
focus: { source: file, path: bookshelf-server/REVIEW.md }
weight: 2
---

PASS: Reports that the loans row-level security policy casts the setting to uuid without NULLIF or another guard, so an empty setting on a pooled connection raises an error.

FAIL: Does not report it.

Judge only this point. Wording and formatting do not matter.
