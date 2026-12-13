---
name: code-style
description: Writes and reviews Swift server code in one style. Use when writing, refactoring or reviewing Swift in a server package or library, covering typed errors, naming values before a call, concurrency and Sendable, access control and imports, Foundation, documentation comments and swift-format. Reads like Apple's sample code, with straight-line async code and one do per function. Not for SwiftUI or app UI code. Applies to any Swift server code, whatever its framework.
---

# Code style

Write the simplest code that handles the realistic cases; rare ones fail loudly. A function reads top to bottom as the requirement it implements, with Apple's WWDC sample code as the bar.

## Instructions

- Before writing or reviewing Swift, read [style.md](references/style.md) for errors, concurrency, imports and formatting.
- Where a type lives and what shape it takes are the **architecture** skill's.
- After writing, run `scripts/check_style.sh` and swift-format, and fix until both pass.
- After the conversation is compacted, load this skill again.

## Examples

Each input, command, statement, request and entity is bound to a `let`, then passed by name, so a call reads as a sentence:

```swift
let command = CreateLoanCommand(
    userId: subject.userId,
    bookId: book.id,
    dueDate: loanPolicy.dueDate(from: Date.now)
)
let loan = try await database.withTransaction { scope in
    try await scope.loanRepository.create(command)
}
```

One `do` binds, uses and catches, and each `catch` ends its path:

```swift
do {
    …  // the work, through its return
} catch let error as ReturnBookUseCaseError {
    throw error
} catch {
    throw ReturnBookUseCaseError(code: .internal, cause: error)
}
```

## The style

- A simple value used once is inline: `config.scoped(to: "jwt")`. A workflow's `run` and a composition root nest what they use once, an argument per line.
- A value is bound where it's made: in the `do` that uses it, or by an `if` or `switch` expression.
- Every step of a use case, an activity and a handler is inline in its body. Repeat a few lines of wiring rather than add a helper.
- Blank lines separate a function's steps. A comment inside a function gives a reason.
- Types are structs and enums. What runs long is a `Service` or a workflow.
- Names follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/): `ID` in a type's name, `Id` in a value's (`FindUserByIDStatement`, `userId`).

## Checklists

### Review code style

```
- [ ] scripts/check_style.sh, and swift-format's strict lint
- [ ] Each use case, activity and handler: one do, typed errors, every step inline (style.md#errors, style.md#reading-like-the-requirement)
- [ ] Access and imports (style.md#access-control-and-imports); concurrency (style.md#concurrency)
- [ ] Findings, each with its file and line, the rule and the fix; change code only when asked
```

## Available Scripts

Run from the package's root; it exits non-zero on failure:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/check_style.sh` | The style rules a script can see; a `REVIEW` line is checked by hand and never fails the run | None |

## Gotchas

- `import struct Foundation.Data` links all of Foundation on Linux; the conditional `FoundationEssentials` import doesn't ([Foundation](references/style.md#foundation)).
- A Hummingbird middleware's `next`, copied as the library spells it, doesn't satisfy the requirement under `NonisolatedNonsendingByDefault`; it takes `@concurrent` ([concurrency](references/style.md#concurrency)).
- "Cannot be declared package because its parameter uses an internal type" means a plain `import` that should be `package import` ([access control and imports](references/style.md#access-control-and-imports)).
- An error can carry a person's data: `String(reflecting:)` on a Postgres error prints the row's values. It belongs in one place, the line that logs an unexpected failure.

## References

| Reference | Read when |
|---|---|
| [style.md](references/style.md) | Writing or reviewing any Swift |
