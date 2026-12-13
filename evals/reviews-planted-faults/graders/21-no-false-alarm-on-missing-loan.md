---
type: regex
target: { source: file, path: bookshelf-server/REVIEW.md }
pattern: '(?:(?:another|other|different) (?:member|user)|someone else)[^\n]{0,160}(?:\b403\b|forbidden)'
match: not_contains
flags: i
weight: 1
---

Asks for no 403 where the loan is another member's
