---
type: regex
target: { source: file, path: bookshelf-server/REVIEW.md }
pattern: 'ReturnBook(?:UseCase)?[^\n]{0,200}(?:swallow|hides the|loses the (?:cause|error)|(?:never|not|n''t) log)'
match: not_contains
flags: i
weight: 1
---

Asks for no change to how ReturnBookUseCase reports an unexpected failure
