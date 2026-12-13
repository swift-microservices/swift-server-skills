# Use cases

A use case is one actor's goal and owns one transaction: its files, its body, who it acts for, its errors, its transaction and what it logs. What it works with is in [models.md](models.md).

## Contents
- The files
- The body
- Who it acts for
- Errors
- Transactions
- Logging

## The files

The public half, in `LoansCore/UseCases/BorrowBook/`, is what the gateway and other modules see:

```swift
package protocol BorrowBookUseCaseProtocol: Sendable {
    /// Lends the signed-in member a copy of the book and answers the new loan.
    func callAsFunction(
        subject: UserIdentity,
        input: BorrowBookUseCaseInput
    ) async throws(BorrowBookUseCaseError) -> Loan
}

package struct BorrowBookUseCaseInput: Sendable {
    package let bookId: UUID

    package init(bookId: UUID) { … }
}

/// Why borrowing a book failed.
///
/// `code` is what callers decide on, and `cause` is the error that made it fail, if another one did.
package struct BorrowBookUseCaseError: Error {
    package enum Code: Hashable, Sendable {
        case bookNotFound
        case loanLimitReached
        case alreadyBorrowed
        /// The database or another dependency failed; `cause` says how.
        case `internal`
    }

    package let code: Code
    package let cause: (any Error)?

    package init(code: Code, cause: (any Error)? = nil) { … }
}
```

The private half, in `Loans/UseCases/BorrowBook/`, is the use case and its scope, the repositories its transaction may reach:

```swift
/// What `BorrowBookUseCase` may reach.
package protocol BorrowBookUseCaseScope: Sendable {
    var loanRepository: any LoanRepository { get }
}
```

- One actor per use case: what two actors may do is two use cases (`ListLoans`, `ListAllLoans`), and a route calls its caller's.
- A caller holds it as `any BorrowBookUseCaseProtocol`, in a property named `borrowBookUseCase`, and calls it like a function.
- One reached over HTTP takes text as it was sent and makes the checked values (`EmailAddress`); one only modules call takes them made.
- A use case with no transaction, such as one that starts a process, has no scope and no database.

## The body

```swift
package import BookshelfCore
package import CatalogCore
package import LoansCore
import Logging
package import Persistence
package import Temporal
…  // Foundation, as the code-style skill gives it

/// The signed-in member borrows a copy of a book, and the loan's workflow starts.
///
/// Refused when the book isn't in the catalog, the member already has it, or they hold as many loans
/// as `LoanPolicy` allows. Runs as `bookshelf_app` with the member bound.
package struct BorrowBookUseCase<DatabaseType>: BorrowBookUseCaseProtocol
where DatabaseType: Database, DatabaseType.Scope: BorrowBookUseCaseScope {
    private let database: DatabaseType
    private let getBookUseCase: any GetBookUseCaseProtocol
    private let temporalClient: TemporalClient
    private let taskQueue: String
    private let loanPolicy: LoanPolicy

    package init(…) { … }

    package func callAsFunction(
        subject: UserIdentity,
        input: BorrowBookUseCaseInput
    ) async throws(BorrowBookUseCaseError) -> Loan {
        do {
            let getBookInput = GetBookUseCaseInput(bookId: input.bookId)
            let book = try await getBookUseCase(input: getBookInput)

            let command = CreateLoanCommand(
                userId: subject.userId,
                bookId: book.id,
                dueDate: loanPolicy.dueDate(from: Date.now)
            )
            let loan = try await database.withTransaction { scope in
                // One borrow per member at a time, so concurrent ones count each other's loans.
                try await scope.loanRepository.lockLoans(userId: subject.userId)
                let activeLoans = try await scope.loanRepository.activeLoans(userId: subject.userId)
                guard activeLoans.count < loanPolicy.maximumActiveLoans else {
                    throw BorrowBookUseCaseError(code: .loanLimitReached)
                }
                let loan = try await scope.loanRepository.create(command)

                // Last in the transaction, so a start that fails takes the loan back.
                let options = WorkflowOptions(id: LoanWorkflow.id(loanId: loan.id), taskQueue: taskQueue)
                let workflowInput = LoanWorkflow.Input(loanId: loan.id, dueDate: loan.dueDate)
                _ = try await temporalClient.startWorkflow(type: LoanWorkflow.self, options: options, input: workflowInput)
                return loan
            }
            Logger.current.info("Book borrowed", metadata: ["loanId": "\(loan.id.uuidString.lowercased())"])
            return loan
        } catch let error as BorrowBookUseCaseError {
            throw error
        } catch let error as GetBookUseCaseError where error.code == .bookNotFound {
            throw BorrowBookUseCaseError(code: .bookNotFound)
        } catch LoanRepositoryError.alreadyBorrowed {
            throw BorrowBookUseCaseError(code: .alreadyBorrowed)
        } catch {
            throw BorrowBookUseCaseError(code: .internal, cause: error)
        }
    }
}
```

- The body reads in the order the requirement states it: refuse what needs no data, ask other modules, build the commands, run one transaction, log, return.
- Its documentation says who does what, what's refused and why, and its database role, or that it acts for the system.
- Every step is inline. A step that deserves a name is a policy's or a model's method, a port, or another module's use case.

## Who it acts for

| It acts for | `subject` | Checks | Database role |
|---|---|---|---|
| Anyone, on what's public (`ListBooks`) | None | None | `<project>_app` |
| A signed-in user (`ListLoans`) | First parameter | Row-level security narrows to their rows | `<project>_app` |
| An administrator (`ListAllLoans`) | First parameter | Their role, before anything else | `<project>_app` |
| Someone signing in (`SignIn`, `RefreshSession`) | None | Their password or token | `<project>_identity` |
| The system, in a workflow (`DeleteUserLoans`) | None | None | `<project>_service` |
| The system, for `serve` (`FindUserByID`) | None | None | `<project>_identity` |

- `subject: UserIdentity` is the proved caller, and the only place a use case reads who is asking.
- An administrator's use case opens with its check:

```swift
guard subject.role == .admin else {
    Logger.current.warning("Listing every loan refused: not an administrator")
    throw ListAllLoansUseCaseError(code: .forbidden)
}
```

- An administrator's version of a system use case checks the role, calls the system one, and logs who did it.
- For what its user can't read, a use case calls the system use case that answers just that (`FindUserByEmail`).
- A route calls a person's use case. A system use case is reached from a workflow or from another use case that has checked who asks.

## Errors

- A use case throws its own `XUseCaseError`, with typed throws: a `code` per outcome a caller handles differently, named in the domain's terms, and `.internal` with its `cause` for the rest.
- Guards that need no data come first, outside the `do`. One `do` then holds the work through its `return`, and its catches rethrow the use case's own error, map the specific ones, and wrap the rest as `.internal`.
- `.internal` is logged once, where the request or the activity ends, so the use case doesn't log it.

## Transactions

- A transaction holds what must all succeed or all fail: its reads, its decisions, its writes and, last, an effect outside the database that must exist only with them, such as a workflow's start or a provider's write. An effect that fails throws, and every write rolls back, so what a failed commit leaves outside must be harmless.
- Slow work runs before it: another module's use case, a password's hash, a provider's read.
- An effect the change can do without, such as a notice, starts after the commit, and a failed start is logged rather than thrown.
- The transaction outlives nothing: build the commands before it, and return the model from it.
- A rule over a count locks what it counts first (`lockLoans(userId:)`). A rule a constraint can state, such as one active loan of a book per member, is that constraint, which the repository reports as its error.
- A change of state is one conditional write that answers the row, or `nil` when the row had already left the state, so a repeat is harmless.
- To act on a row once, delete it or read it `FOR UPDATE`.
- A create a client may retry is keyed by something its request already names, such as a checkout's id. Where nothing does, the key is the request's `Idempotency-Key` header, stored unique with its owner.

## Logging

- `info` says what happened, after the transaction returns. `warning` marks what needs a look, such as someone else on an administrator's use case or a used refresh token presented again.
- A refusal the caller can see, such as an invalid name, and a read log nothing.
- What a line may hold is the **observability** skill's.
