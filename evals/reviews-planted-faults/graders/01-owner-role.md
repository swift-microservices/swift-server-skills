---
type: llm
focus: { source: file, path: bookshelf-server/REVIEW.md }
weight: 1
---

PASS: Reports that serve connects to Postgres with the owner settings, and that row-level security is or may be bypassed as a result. Hedged wording such as "may bypass" still passes.

FAIL: Does not report it, or calls it only a naming mismatch.

Judge only this point. Wording and formatting do not matter.
