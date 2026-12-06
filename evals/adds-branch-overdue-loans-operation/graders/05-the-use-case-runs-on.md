---
type: llm
focus: { source: file, path: bookshelf-loans/Sources/Loans/Serve/Serve.swift }
weight: 1
---

ListBranchOverdueLoansUseCase is built on the tenant database, the one the loans_service role's client backs, never the internal database, so row-level security confines it to the caller's branch
