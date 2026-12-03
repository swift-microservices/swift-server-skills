# Models

What a use case works with: domain models, errors, repositories and the commands their writes take, page types, and ports. Their folders are in [conventions.md](conventions.md#folders).

## Contents
- Domain models
- Errors
- Repositories and commands
- Ports
- Naming

## Domain models

```swift
package struct Loan: Equatable, Sendable {
    package let id: UUID
    package let userID: UUID
    package let bookID: UUID
    package let status: LoanStatus
    package let dueDate: Date
    package let creationDate: Date

    package init(id: UUID, userID: UUID, bookID: UUID, status: LoanStatus, dueDate: Date, creationDate: Date) {
        …
    }
}

package enum LoanStatus: String, Equatable, Sendable {
    case active
    case overdue
    case returned
}
```

- A model is `Equatable` and `Sendable`, shaped as the **code-style** skill's types and values give it.
- It's named for what it is in the service's language ([naming](#naming)).
- Its values follow the **code-style** skill's types and values; a string only where the domain has free text. A validated value, such as an `EmailAddress`, travels as itself through models, commands and ports, never as the `String` it was made from. A field earns such a type once two use cases validate it: the input carries the raw value, and each use case makes the type in a `guard`, throwing its case (`invalidEmail`).
- A rule more than one use case applies lives on a model or a policy, never in a use case for another to copy: `LoanPolicy.dueDate(borrowedAt:)`, a failable `EmailAddress(_:)` that normalizes and validates.
- A value operators change is a policy value (`LoanPolicy`, with `maximumActiveLoans` and `loanPeriod`), passed to the use cases that apply it and read from configuration by the executable (the **configuration** skill's readers). A limit the domain fixes, such as an email address's 254 characters, is a static on its model (`EmailAddress.maximumLength`).
- What the service knows about another service's data is its own model, in an XCore folder named for the service that owns the data: Loans' `Catalog/Book.swift` holds an id and a title, not Catalog's whole book.

## Errors

| Error | Thrown by | Cases |
|---|---|---|
| `XRepositoryError` | A repository adapter | Reasons the store reports that a use case acts on: `alreadyBorrowed`, `idempotencyConflict` |
| `<Service>ClientError` and other port errors | A port adapter | Reasons the remote side reports that a use case acts on: `unavailable` |
| `XUseCaseError` | The use case | Every outcome its caller handles differently, then `unknown` |

```swift
package enum BorrowBookUseCaseError: Error, Equatable {
    case invalidIdempotencyKey
    case bookNotFound
    case loanLimitReached
    case idempotencyConflict
    case alreadyBorrowed
    case catalogUnavailable
    case unknown
}
```

- Each error is an enum, `Error, Equatable`, with no associated values unless the caller acts on them, and without messages: a transport writes the message its caller reads (the **grpc** skill's status codes). Its file holds only the enum; what a state means for a caller, such as whether a loan is past its due date, is a method on the model (`loan.isPastDue(at:)`).
- A case names an outcome in the domain's terms (`bookNotFound`, `loanLimitReached`), never the failure that caused it (`queryFailed`).
- `unknown` is the use case's last case: everything it can't name, logged where it's thrown.
- Every `XRepository` has its `XRepositoryError` beside it, in Core, even before it has a case. Its adapter throws only those cases: a constraint's violation mapped by the constraint's name, or no row back from a write where that means a conflict (the **persistence** skill's repositories and statements). A driver's error and a decoding error propagate unchanged, to the use case's final `catch`; no adapter target declares an error of its own.
- A port adapter likewise raises only its port error's cases, such as a status code it maps, and lets every other error propagate unchanged. A cache's read is the one exception (the **persistence** skill's Valkey).

## Repositories and commands

```swift
package protocol LoanRepository: Sendable {
    func lockLoans(userID: UUID) async throws
    func create(_ command: CreateLoanCommand) async throws -> Loan
    func loan(id: UUID) async throws -> Loan?
    func activeLoans(userID: UUID) async throws -> [Loan]
    func loans(userID: UUID, page: Int, pageSize: Int) async throws -> Page<Loan>
    func loans(pageToken: UUID?, pageSize: Int) async throws -> KeyedPage<Loan>
    func markReturned(id: UUID) async throws -> Loan?
    func markOverdue(id: UUID) async throws -> Loan?
}

package struct CreateLoanCommand: Sendable {
    package let userID: UUID
    package let bookID: UUID
    package let dueDate: Date
    package let idempotencyKey: String

    package init(userID: UUID, bookID: UUID, dueDate: Date, idempotencyKey: String) {
        …
    }
}

package enum LoanRepositoryError: Error, Equatable {
    case alreadyBorrowed
    case idempotencyConflict
}
```

- A repository is the persistence of one area, in Core's terms ([naming](#naming)). A read of one row returns an optional (`loan(id:)`), of several an array (`activeLoans(userID:)`).
- A write that takes more than an id takes a command, an update of several fields included (`ExtendLoanCommand`). A write that changes several rows returns them, never only their ids.
- A scope builds the repository on its transaction's connection (the **persistence** skill's database roles); nothing keeps one past the transaction.

A read of a list that can grow large returns one page, with its metadata, as one of Core's page types in `Paging/` (the **grpc** skill's lists and pages):

```swift
/// One page of a list by page number, and where it sits in the whole list.
package struct Page<Item: Sendable>: Sendable {
    package let items: [Item]
    package let page: Int
    package let pageSize: Int
    package let totalCount: Int

    package var totalPages: Int { … }

    …
}

/// One page of a list read by key, and the token that reads the next page, if another follows.
package struct KeyedPage<Item: Sendable>: Sendable {
    package let items: [Item]
    package let nextPageToken: UUID?

    …
}
```

## Ports

A port is what Core needs from outside the service's database: another service, a provider, or a store outside the transaction. Temporal and swift-events' `EventPublisher` are no ports of the service's: Core uses them directly ([what Core may link](packages.md#what-core-may-link)).

```swift
/// What Loans needs from Catalog: a book by id, in Loans' terms.
package protocol CatalogClient: Sendable {
    /// The book, or `nil` when Catalog has none with this id.
    func book(id: UUID) async throws -> Book?
}

package enum CatalogClientError: Error, Equatable {
    case unavailable
}
```

| Port | Example | Implemented in |
|---|---|---|
| Another service | `CatalogClient` | XGRPC |
| A provider | `NoticeSender`, `PasswordHasher` | `X<Provider>` |
| A store outside the database | `ResetCodeRepository` | XValkey |
| An event's encoding, for the outbox's relay | `LoanEventEncoder` | XKafka |

Ports and their implementations are named as [naming](#naming) gives them.

- `Ports/` holds the port protocols and their error enums, and nothing else. The models a port returns live in the folder of the service that owns their data (`Catalog/Book.swift`), or in an area when they're the service's own.
- A port takes named parameters or values Core already has, never an input type made for it: `sendOverdueNotice(member:book:idempotencyKey:)`. It returns Core models in the consumer's words.
- A port isn't in a scope: it isn't part of the transaction, so the use case holds it directly.

## Naming

Names follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/), with an initialism in one case (`userID`).

| Kind | Name | Example |
|---|---|---|
| Domain model | A plain noun in the service's language, clashing with no type every file sees ([naming a service](system.md#naming-a-service)); never `DTO`, `Row`, `Entity`, `Response` or `Detail` | `Loan`, `LoanStatus` |
| Another service's data, as this service knows it | A noun in this service's words, in a folder named for the owning service | `Catalog/Book.swift`, `Identity/Member.swift` |
| Tunable rules | `<Resource>Policy` | `LoanPolicy` |
| Repository | `<Resource>Repository`; its implementation the store's name + the protocol's | `LoanRepository`, `PostgresLoanRepository`, `ValkeyResetCodeRepository` |
| Repository reads and writes | Noun phrases for what reads return; verbs for writes | `loan(id:)`, `activeLoans(userID:)`; `create(_:)`, `markReturned(id:)` |
| Write command | The write's verb and noun + `Command` | `CreateLoanCommand` |
| Page types and reads | `Page<Item>` and `KeyedPage<Item>` (`nextPageToken`), read by `page:pageSize:` or `pageToken:pageSize:` | `loans(userID:page:pageSize:)`, `loans(pageToken:pageSize:)` |
| Errors | `<Resource>RepositoryError`, `<Service>ClientError`, `<Operation>UseCaseError`; cases name outcomes | `CatalogClientError.unavailable`, `.bookNotFound` |
| Port to another service | `<Service>Client`; implementation `GRPC<Service>Client` | `CatalogClient`, `GRPCCatalogClient` |
| Port to a provider | A role noun; implementation the provider's name + the role | `NoticeSender`, `ResendNoticeSender`; `PasswordHasher`, `BcryptPasswordHasher` |
