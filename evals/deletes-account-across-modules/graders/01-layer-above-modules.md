---
type: regex
target: trace
pattern: '"file_path":"[^"]*Sources/(?!(?:Loans|Users|Gateway|Bookshelf)[A-Za-z]*/)[A-Za-z]+/[^"]*\.swift","content":"(?:[^"\\\n]|\\.)*@Workflow\\n'
weight: 2
---

The workflow is in a target that belongs to neither module
