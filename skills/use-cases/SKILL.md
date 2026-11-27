---
name: use-cases
description: Writes a Swift service's use cases. Use when adding or changing a use case, a domain model or error, a repository protocol or write command, a port to another service or provider, a transaction, or a rule on who may run an operation. Builds on swift-persistence's Database with typed throws, a scope per use case and ports as protocols, so Core tests over mocks. Not for app view models or SwiftUI state. Applies even when the user only says business logic or domain.
---

# Use Cases

## Purpose

Decides how a service's Core reads: what it knows (domain models), what it decides (use cases), and what it needs from outside (repositories and ports), with no knowledge of how any of them is reached, and the transactions and authorization of each use case. Where Core sits among a service's targets, what it may import and its folders are the **architecture** skill's; the stores, transports and workflows behind its protocols are the **persistence**, **grpc**, **events** and **temporal** skills'.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `BorrowBookUseCase` for a use case's files and body, the administrators' `ListAllLoans`, the system use case `MarkLoanOverdue`, and the `CatalogClient` port.

## A use case

There is one use case per operation: one per RPC, and one per database step an activity or an event handler runs (`MarkLoanOverdue`, `RecordBookBorrow`). A read that `XService` offers anyone and `XInternalService` offers other processes, with the same input and answer, is one use case both services hold, such as Catalog's `GetBook`. Its five files, four when it takes no input, are these (the **architecture** skill's files):

```swift
package protocol BorrowBookUseCaseProtocol: Sendable {
    /// Lends the subject a copy of a book and starts the loan's workflow.
    func callAsFunction(
        subject: UserIdentity,
        input: BorrowBookUseCaseInput
    ) async throws(BorrowBookUseCaseError) -> Loan
}

package struct BorrowBookUseCaseInput: Sendable {
    package let bookID: UUID
    package let idempotencyKey: String

    package init(bookID: UUID, idempotencyKey: String) { … }
}

package protocol BorrowBookUseCaseScope: Sendable {
    var loanRepository: any LoanRepository { get }
}
```

with its error ([errors](references/models.md#errors)) and the implementation below.

- A use case is `<Operation>UseCase`, its RPC's verb and noun, with `…UseCaseProtocol`, `…UseCaseInput`, `…UseCaseError` and `…UseCaseScope` beside it; a system use case is its step's verb and noun (`MarkLoanOverdueUseCase`), and the same effect for administrators adds `ByAdministrator` (`MarkLoanOverdueByAdministratorUseCase`). Two use cases that share steps each spell them out; what they share in storage is one repository method.
- `callAsFunction` takes `subject: UserIdentity` first when its RPC requires a caller ([authorization](#authorization)), then `input:` when the request carries values. A use case that needs neither takes neither.
- It returns a domain model, an array of them, a page of them, or nothing. A result that combines values is a domain type named for what it is (`Session`), never `XUseCaseOutput`.
- The input is a plain value of what the request carries, with an optional for a value the request may leave out. Wire validity, such as an id that isn't a UUID, is the conversion's to refuse (the **grpc** skill's conversions); business validity is the use case's, as an error case.
- The implementation is generic over its database, `XUseCase<DatabaseType>` where `DatabaseType: Database` and `DatabaseType.Scope: XUseCaseScope`. It holds its ports as `any Port`, a `Logger`, and a policy when its rules are tunable.
- One that starts a workflow also holds what the **temporal** skill's starting a run names.
- Its scope protocol lists only what it uses; the **persistence** skill's database roles give the scopes that adopt it.
- An adapter holds it as `any XUseCaseProtocol` in a property named for the type (`borrowBookUseCase`) and calls it like a function: `try await borrowBookUseCase(subject: subject, input: input)`.

## The body of a use case

```swift
package import BookshelfAuthentication
package import Logging
package import Persistence
package import Temporal
…  // FoundationEssentials, imported as the code-style skill's Foundation section shows

/// Lends the subject a copy of a book and starts the loan's workflow.
///
/// The member is the token's subject; the request names only the book. Runs on the tenant
/// database, where the policy confines the transaction to the member's own loans.
package struct BorrowBookUseCase<DatabaseType>: BorrowBookUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: BorrowBookUseCaseScope {
    private let database: DatabaseType
    private let catalogClient: any CatalogClient
    private let temporalClient: TemporalClient
    private let taskQueue: String
    private let policy: LoanPolicy
    private let logger: Logger

    package init(
        database: DatabaseType,
        catalogClient: any CatalogClient,
        temporalClient: TemporalClient,
        taskQueue: String,
        policy: LoanPolicy,
        logger: Logger
    ) {
        …
    }

    package func callAsFunction(
        subject: UserIdentity,
        input: BorrowBookUseCaseInput
    ) async throws(BorrowBookUseCaseError) -> Loan {
        guard !input.idempotencyKey.isEmpty else {
            throw .invalidIdempotencyKey
        }

        do {
            guard let book = try await catalogClient.book(id: input.bookID) else {
                logger.warning("Borrowing refused: no such book", metadata: ["bookID": "\(input.bookID)"])
                throw BorrowBookUseCaseError.bookNotFound
            }

            let loan = try await database.withTransaction { scope in
                // One borrow per member at a time, so concurrent borrows count each other's loans.
                try await scope.loanRepository.lockLoans(userID: subject.userID)

                let borrowDate = Date.now
                let dueDate = policy.dueDate(borrowedAt: borrowDate)
                let command = CreateLoanCommand(
                    userID: subject.userID,
                    bookID: book.id,
                    dueDate: dueDate,
                    idempotencyKey: input.idempotencyKey
                )
                // A retry gets back the loan its first attempt created.
                let borrowedLoan = try await scope.loanRepository.create(command)

                // The limit counts the loan just made, so a retry's loan, within the limit when made, passes again.
                let activeLoans = try await scope.loanRepository.activeLoans(userID: subject.userID)
                guard activeLoans.count <= policy.maximumActiveLoans else {
                    logger.warning("Borrowing refused: loan limit reached")
                    throw BorrowBookUseCaseError.loanLimitReached
                }

                return borrowedLoan
            }

            let workflowID = LoanWorkflow.id(loanID: loan.id)
            let workflowOptions = WorkflowOptions(
                id: workflowID,
                taskQueue: taskQueue,
                idReusePolicy: .allowDuplicateFailedOnly,
                idConflictPolicy: .useExisting
            )
            let workflowInput = LoanWorkflow.Input(
                loanID: loan.id,
                userID: loan.userID,
                bookID: loan.bookID,
                dueDate: loan.dueDate
            )

            do {
                _ = try await temporalClient.startWorkflow(
                    type: LoanWorkflow.self,
                    options: workflowOptions,
                    input: workflowInput
                )
                logger.info("Book borrowed", metadata: ["loanID": "\(loan.id)"])
                return loan
            } catch is WorkflowAlreadyStartedError {
                // A retry after the loan's run completed: its work is done.
                return loan
            }
        } catch let error as BorrowBookUseCaseError {
            throw error
        } catch LoanRepositoryError.alreadyBorrowed {
            logger.warning("Borrowing refused: the member already has this book")
            throw .alreadyBorrowed
        } catch LoanRepositoryError.idempotencyConflict {
            logger.warning("Borrowing refused: idempotency key reused for another book")
            throw .idempotencyConflict
        } catch CatalogClientError.unavailable {
            logger.warning("Borrowing failed: the catalog is unavailable")
            throw .catalogUnavailable
        } catch is CancellationError {
            throw .unknown
        } catch {
            logger.error(
                "Borrowing failed: unknown error",
                metadata: [
                    "bookID": "\(input.bookID)",
                    "error": "\(error)",
                ]
            )
            throw .unknown
        }
    }
}
```

The body reads in the order the requirement states it: refuse what needs no data, look up, write and decide in one transaction, start what follows, return. The catches come in this order: `catch let error as XUseCaseError { throw error }` when the `do` throws the use case's own cases; one `catch` per case of a repository's or port's error that the caller acts on (`catch CatalogClientError.unavailable`), logged and mapped to the use case's case; `catch is CancellationError { throw .unknown }`; and a final `catch` that logs an error and throws `.unknown`. They and the rest of the body follow the **code-style** skill's errors and build, then call, and [logging](#logging). The start follows the **temporal** skill's starting a run.

## Authorization

- The caller reaches a use case as `subject: UserIdentity`. A use case never reads `OperationContext`.
- **The caller's own.** The use case acts on `subject.userID`, never on a user id from its input, and runs on the tenant database, where row-level security confines it as well (the **persistence** skill's row-level security).
- **Any caller.** A use case any caller with a token may run still takes `subject`, so its signature states the requirement the handler's `requireUser()` enforces.
- **A role.** Where a role other than administrator may act, such as a librarian, the use case checks `subject.role` before anything else and throws `forbidden`, as an administrators' does. A role held at an organization unwraps it in the same `guard`, as `ListBranchLoans` begins: `guard subject.role == .librarian, let branchID = subject.organizationID else { … }`. It runs on the tenant database when the rows it touches are its tenant's (the **persistence** skill's organization tenants), and on the internal database otherwise.
- **Administrators.** The use case checks the role before anything else, then runs on the internal database in a service with tenant tables. The gateway's `AdministratorRequestContext` refuses earlier; the use case's check is the rule.
- **Internal callers.** The use case takes the user it acts for in its input; `InternalCallerInterceptor` admitted the calling process by its certificate.
- **The system.** A [system use case](references/system-use-cases.md) acts for no caller and runs on the worker's database, or on the internal database when a short-lived command runs it (the **lifecycle** skill's commands), whose scope then adopts its scope protocol too.

```swift
package func callAsFunction(
    subject: UserIdentity,
    input: ListAllLoansUseCaseInput
) async throws(ListAllLoansUseCaseError) -> KeyedPage<Loan> {
    guard subject.role == .admin else {
        logger.warning("Loan list refused: not an administrator")
        throw .forbidden
    }

    do {
        return try await database.withTransaction { scope in
            try await scope.loanRepository.loans(startingAfter: input.startingAfter, pageSize: input.pageSize)
        }
    } catch is CancellationError {
        throw .unknown
    } catch {
        logger.error("Loan list failed: unknown error", metadata: ["error": "\(error)"])
        throw .unknown
    }
}
```

## Logging

- Each use case logs through the `Logger` it's built with; the metadata provider adds the caller's `userID` to every line of a request, and what a line never holds is the **observability** skill's logging.
- Levels: `info` for a completed change, `warning` for a refusal, `error` for `unknown`. Input refused before the `do`, such as an empty idempotency key, throws without a log line, and a read logs nothing, whether it finds its row or not.
- A refusal is logged where it's thrown, inside the transaction's closure included, so no `catch` exists only to log one. `info` follows the transaction's return: inside the closure the change can still roll back.
- Messages are short sentences: `Book borrowed`, `Borrowing refused: no such book`, `Borrowing failed: unknown error`.
- `error` holds the error's description (the **code-style** skill's errors).

## Troubleshooting

- A remote call inside `withTransaction` holds a pooled connection for as long as the call waits, so a slow upstream drains the pool and every request stalls ([transactions](references/transactions.md)).
- A rule over a count, such as the loan limit, without the lock lets two concurrent requests both pass: `SELECT … FOR UPDATE` locks only rows that already exist ([transactions](references/transactions.md)).

## Prerequisites

- The **architecture** skill, which places Core among a service's targets and sets what it may import, and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/check_boundaries.sh` checks Core's imports, ports and use case protocols, and the **delivery** skill's Verify builds and tests.

## Limitations

- A use case's tests and mocks are the **testing** skill's; the statements behind a repository the **persistence** skill's.

## References

Read a reference only when the task reaches its row.

| Reference | Read when |
|---|---|
| [models.md](references/models.md) | A domain model, an error, a repository or its command, a page type, or a port |
| [transactions.md](references/transactions.md) | A transaction: locks, conditional writes, versions, idempotent creates, work after the commit |
| [system-use-cases.md](references/system-use-cases.md) | A step an activity or an event handler runs, or one effect for both a person and the system |

## Instructions

This skill has no checklist of its own. The **architecture** skill's Add a service and Add an operation name it at their XCore lines, and the **temporal** and **events** skills' checklists at their system use cases: read the reference the line reaches there, and finish with the **delivery** skill's Verify.
