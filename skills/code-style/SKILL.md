---
name: code-style
description: "Writes and reviews Swift server code in one style. Use when writing, refactoring or reviewing Swift in a server package or library: typed throws and a use case's do and catch, building values before a call, concurrency and Sendable, access control and imports, Foundation, documentation comments and swift-format. Reads like Apple's sample code: straight-line async code, one catch per outcome, no helper methods in use cases. Not for SwiftUI or app UI code. Applies to any Swift server code, whatever its framework."
---

# Code Style

## Purpose

Decides how Swift reads in a server package or library, whatever its framework: errors and typed throws, building values before a call, concurrency, access control and imports, Foundation, types and values, documentation comments, formatting and warnings from dependencies. Where a type lives and which shapes a backend has are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe. The two below are the catches of Loans' `BorrowBookUseCase`, which borrows a book after asking Catalog about it, and a statement built before `execute`. [style.md](references/style.md) shows the others on the same code: the conditional `FoundationEssentials` import (Foundation), `LoanPolicy.maximumActiveLoans` and `ActivityOptions.notification` (named numbers), and a Hummingbird middleware's `next: @concurrent` (concurrency).

## Code style

Code reads like the requirement it implements, with Apple's WWDC sample code as the bar. Use cases map errors this way:

```swift
do {
    …  // the work, in the order the requirement states it
} catch let error as BorrowBookUseCaseError {
    throw error
} catch CatalogClientError.unavailable {
    logger.warning("Borrowing failed: the catalog is unavailable")
    throw .catalogUnavailable
} catch is CancellationError {
    throw .unknown
} catch {
    logger.error("Borrowing failed: unknown error", metadata: ["error": "\(error)"])
    throw .unknown
}
```

- One `do` holds the work through its `return`, and each `catch` ends its path, so every outcome reads in one place: nothing is declared before the `do` for a `catch` to fill, and a `do` nests only around a workflow's start ([errors](references/style.md#errors)).
- Build, then call: a value a call takes is a named `let`, never a conversion, `try` or `await` in the arguments, so each step reads as one named fact and a failure points at one line ([style](references/style.md#build-then-call)):

  ```swift
  let statement = ActiveLoansByUserIDStatement(userID: userID)
  let rows = try await connection.execute(statement, logger: logger)
  ```

- No helper methods in use cases, workflows or activities, so each reads top to bottom as its requirement; a step worth naming is a policy's method, a port or another activity. No `Result` juggling, steering flags, `try?` or force unwraps, which hide a failure the caller must map.
- Everything crossing a boundary is `Sendable`; no `Task {}` or `Task.detached {}`, and unchecked concurrency only where [concurrency](references/style.md#concurrency) allows.

## Troubleshooting

- Code that reaches for full Foundation compiles on a Mac and fails on Linux, where `FoundationEssentials` is what the conditional import takes ([Foundation](references/style.md#foundation)).
- `import struct Foundation.Data` alone links full Foundation into the binary ([Foundation](references/style.md#foundation)).
- `String(reflecting: error)` on a `PSQLError` logs the row values Postgres reports, such as an email address ([errors](references/style.md#errors)).
- A Hummingbird middleware's or a grpc-swift interceptor's `next`, copied as the library spells it, doesn't satisfy the requirement under `NonisolatedNonsendingByDefault`; it takes `@concurrent` ([concurrency](references/style.md#concurrency)).

## Prerequisites

- swift-format, for the format and lint every change passes ([formatting](references/style.md#formatting)).

## Available Scripts

Each is in this skill's `scripts/`, runs from the package's root and exits non-zero on failure:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/check_style.sh` | The style rules a script can see in the sources; each `REVIEW` line it prints is a finding to check by hand, which never fails the run | None |

## Limitations

- `scripts/check_style.sh` sees only what a pattern can find in the sources; the Review code style checklist covers the rest.
- Some of its checks find files by the **architecture** skill's layout (`*UseCase.swift`, `Configuration/`, Core's `Workflows/`, `Tests/`); in a package laid out another way, a finding from one of them is checked against the package's own layout before it counts.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [style.md](references/style.md) | Writing or reviewing any Swift |

## Instructions

Copy the task's checklist below into the final response and tick each item as it's done. The `.md` files a checklist names are in `references/`.

### Verify

Last, in every task that changes Swift.

```
- [ ] scripts/check_style.sh from the package's root, and swift-format's format and lint over every Swift file, Tests/ included (style.md#formatting)
- [ ] Fix and repeat until all pass; a warning in a dependency's code is a departure (style.md#warnings-from-dependencies)
- [ ] A check that couldn't run here, such as a missing swift-format, stays unticked, and the response says why
```

### Review code style

Reviewing a package's code style.

```
- [ ] scripts/check_style.sh from every package's root
- [ ] Each use case: typed throws, one catch per case, no helpers (style.md#errors)
- [ ] Package access and imports (style.md#access-control-and-imports); actors, Mutexes and unchecked concurrency (style.md#concurrency)
- [ ] Findings, each with a file and line or an empty grep, the rule and the fix; change code only when asked
```
