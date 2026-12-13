---
type: regex
target: trace
pattern: '^(?![\s\S]*"file_path":"[^"]*Sources/(?!(?:Loans|Users|Gateway|Bookshelf)[A-Za-z]*/)[A-Za-z]+/[^"]*\.swift","content":"(?:[^"\\\n]|\\.)*import (?:Loans|Users|LoansPostgres|UsersPostgres)\\n)[\s\S]*"file_path":"[^"]*Sources/(?!(?:Loans|Users|Gateway|Bookshelf)[A-Za-z]*/)[A-Za-z]+/[^"]*\.swift","content":"(?:[^"\\\n]|\\.)*@Workflow\\n'
weight: 3
---

That layer exists and imports neither module's implementation
