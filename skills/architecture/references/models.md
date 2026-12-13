# Models, repositories and ports

What a use case works with. Folders and names are in [modules.md](modules.md).

## Contents
- Models
- Policies
- Repository protocols and commands
- Ports

## Models

```swift
package struct Loan: Equatable, Sendable {
    package let id: UUID
    package let userId: UUID
    package let bookId: UUID
    package let status: LoanStatus
    package let dueDate: Date
    package let creationDate: Date

    package init(…) { … }
}

package enum LoanStatus: String, Sendable {
    case active
    case overdue
    case returned
}
```

- A model is a struct of `let`s. It lives in `X/Models` until a caller needs it in `XCore`.
- A value with a format, rule or validation of its own gets a type with a failable initializer, `EmailAddress(rawValue:)`, which trims, checks and normalizes. Everything else is a well-named `String` or `Int`, and a lone check is a `guard` in the use case.
- A fixed set is a `String` enum. A set that grows is a `RawRepresentable` struct with static members, such as `UserRole`.
- A rule over a model's own values is its method: `loan.isPastDue(at:)`.

## Policies

A policy holds the values that decide behaviour and says why each is set so:

```swift
/// How long a loan runs, and how many a member may hold.
package struct LoanPolicy: Equatable, Sendable {
    /// Low enough that popular books stay on the shelf.
    package let maximumActiveLoans: Int
    package let loanPeriod: Duration

    package init(maximumActiveLoans: Int, loanPeriod: Duration) { … }

    /// When a loan made at `date` is due.
    package func dueDate(from date: Date) -> Date {
        date.addingTimeInterval(loanPeriod / .seconds(1))
    }
}
```

- A policy takes the date it counts from, so a test calls it with any instant; the use case hands it `Date.now`.
- The executable reads it from configuration (the **configuration** skill).

## Repository protocols and commands

```swift
package protocol LoanRepository: Sendable {
    /// Takes the transaction's lock on the member's loans.
    func lockLoans(userId: UUID) async throws
    /// The loan with the id, or `nil` when there is none.
    func loan(id: UUID) async throws -> Loan?
    func activeLoans(userId: UUID) async throws -> [Loan]
    /// The page of the member's loans, newest first, and how many there are.
    func loans(userId: UUID, page: Int, pageSize: Int) async throws -> Page<Loan>
    /// Creates the command's loan, with the id the database assigns, and returns it.
    ///
    /// - Throws: `LoanRepositoryError.alreadyBorrowed` when the member has the book on loan.
    func create(_ command: CreateLoanCommand) async throws -> Loan
    /// Moves the loan to the command's due date and returns it, or `nil` when it isn't active.
    func update(id: UUID, with command: ExtendLoanCommand) async throws -> Loan?
    /// Deletes the user's loans.
    func deleteAll(userId: UUID) async throws
}
```

- Repositories carry data; use cases carry rules.
- `create(_:)` and `upsert(_:)` return the row. Reads are nouns that answer a row or `nil`, an array, or a `Page`. `update(id:with:)` takes a command of what it sets, `delete(…)` returns the row, and `deleteAll(…)` returns nothing. Any other verb says why in its documentation.
- A command is a struct of checked values. It carries no id and no creation date, since the database assigns both.
- A conflict a use case decides on is a case of the repository's `XRepositoryError`, so a database error, whose detail may name a person, stays in the adapter. A repository with no such conflict has no error type.
- `Page` is `<Project>Core`'s: its items, and the page's number, its size and the total count.

## Ports

A port is a protocol named for what it does, taking and answering the module's own models:

```swift
/// The emails a loan sends.
///
/// Two sends with the same idempotency key are one email, so a retried send is sent once.
package protocol LoanEmailSender: Sendable {
    /// Tells a member their loan is overdue.
    func sendOverdueNotice(to email: EmailAddress, bookTitle: String, idempotencyKey: String) async throws
}
```

- A use case's port is in `X/Ports`, a workflow's in its own `Ports/`, and one several modules call in `XCore`.
- Its adapter adds the technology to its name, `ResendLoanEmailSender`, in the target `LoansResend`. It takes its client and plain settings in its initializer, and its SDK's types stay inside it.
- An adapter's errors carry no personal data or secrets, since Temporal stores them: a client error that describes the request is replaced by its cause.
- Another module is no port: a use case holds its `XCore` protocol directly.
