# Swift style

## Contents
- Reading like the requirement
- Errors
- Concurrency
- Access control and imports
- Foundation
- Types and values
- Documentation comments
- Formatting

## Reading like the requirement

- A use case, a workflow's `run`, an activity and a handler read as: refuse what isn't allowed, do the work, record what happened, return.
- `guard` for refusals and unwrapping, its `else` doing one thing. `switch` over every case of an outcome; `if case` when one case matters.
- A step that deserves a name is a policy's or a model's method, a port, an activity or a child workflow.
- Names say what a value is (`activeLoans`, `identityConfig`). States read as conditions (`expired`, `isOverdue`).
- A number that decides behaviour is named where it belongs: `LoanPolicy.maximumActiveLoans`, `EmailAddress.maximumLength`, `ActivityOptions.email`.
- `// MARK:` names the sections of a composition root and the groups of a router.

## Errors

- A use case throws its own error with typed throws, `async throws(BorrowBookUseCaseError)`. Repositories, ports and handlers use untyped `throws`.
- Guards that need no data come first. Then one `do` holds the work through its `return`, as the function's last statement.
- Its catches go from specific to general: rethrow the function's own error, map each error the caller acts on, then wrap the rest with its cause.
- `catch let error as GetBookUseCaseError where error.code == .bookNotFound` picks one case of another use case's error.
- A caller that handles every outcome, such as a handler, switches over `error.code` with no `default`, so a code added later fails its build.
- A function with a step it can do without gives that step a second `do`, after the first, whose `catch` logs.

## Concurrency

- What crosses a boundary is `Sendable`: models, inputs, commands, errors, protocols. Mutable state shared across tasks is an actor, or a `Mutex` when it's small and touched synchronously.
- Concurrency is structured: `async let` or a task group inside a request, a `Service` for what runs as long as the process, a workflow for what must outlive both.
- CPU-heavy work, such as hashing a password, runs on `NIOThreadPool.singleton.runIfActive { … }`.
- A requirement from a library built without `NonisolatedNonsendingByDefault` is implemented with `@concurrent` on each `async` closure parameter: `next: @concurrent (Request, Context) async throws -> Response`.
- `@unchecked Sendable`, `nonisolated(unsafe)` and `@preconcurrency` sit only in the adapter that wraps the dependency needing one, with the reason on the line above.

## Access control and imports

- `package` is for what another target uses; the rest is internal, and stored dependencies are `private`. `public` is for a library other packages link.
- A `package` struct spells out its `package init`.
- A file imports a target or product `package` when its types appear in the file's `package` declarations, an initializer's parameters and a generic constraint included, and plainly otherwise. A workflow, its activities and a use case that holds a client all `package import Temporal`.
- A file imports every module whose members it uses, which `MemberImportVisibility` checks.

## Foundation

```swift
#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif
```

The block follows the other imports, in each file that uses a Foundation type or a member of one, such as `uuidString` in a log line, at the access level the file needs. Test files import `Foundation`.

## Types and values

- A dependency is held as `any Protocol`; a use case is generic over its database, so the compiler checks its scope. `TemporalClient` is held as the concrete type.
- Protocols exist where substitution is real: use cases, repositories, scopes, databases and ports. Models, commands and policies are concrete.
- Instants are `Date`, durations `Duration`, ids `UUID`, written lowercase in JSON, logs and workflow ids.
- Absence is an optional, and a nullable column.
- A value that can be invalid is checked where it's made, by a failable initializer.
- A call constructs with the type's name (`PaginationMetadata(page: page, …)`); static members stay short (`.seconds(30)`, `.email`).

## Documentation comments

- `///`, opening with one line; what follows says why, or what a caller must know.
- A comment says what the name doesn't, as the code is now, wrapped at 100 columns.
- A file opens with the license header of the repository's `.license_header_template`, where it has one.

## Formatting

- swift-format, with the repository's `.swift-format`, over `Sources`, `Tests` and `Package.swift`:

  ```
  swift format format --in-place --recursive Sources Tests Package.swift
  swift format lint --strict --recursive Sources Tests Package.swift
  ```

- `.swift-format` sets four-space indentation, a line break before each argument of a call that wraps, existing line breaks respected, trailing commas in multi-line collections, and `indentConditionalCompilationBlocks: false`.
- A line past about 130 columns breaks, an argument per line.
