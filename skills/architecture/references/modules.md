# Modules

How a backend splits into modules, what each module's targets hold, where files go and what things are called, and how a process that spans modules is built. Examples are Bookshelf's, the lending library in `SKILL.md`.

## Contents
- Splitting into modules
- A module's targets
- Folders
- Processes that span modules
- Shared targets
- Naming

## Splitting into modules

A module is an area of the business that owns its data and the rules over it. Draw its boundary by data and change:

- **One module** when one kind of change touches both parts, or one transaction must cover both. Borrowing counts a member's active loans and records the new one together, so both are `Loans`.
- **Two modules** when each part has its own data, its own rules and its own reason to change: `Catalog` changes with how books are described, `Loans` with lending policy.
- **Who a person is** splits in two: `Users` owns the account others look up, `Identity` the credentials nobody else sees.

Across a boundary go ids and the few fields the caller needs. Two parts that need a shared table, or a call to each other on every request, are one module.

## A module's targets

**`XCore`** is what the gateway, other modules and `Workflows` may use, so it's small and links only `<Project>Core`, plus a library whose types callers pass:

- each use case's protocol, input and error
- the models those return
- a port several modules call, such as a payment provider's

**`X`** is the implementation, linked by the executable and the module's own adapters. It holds no SQL, no HTTP and no SDK type.

**`XPostgres`** and each **`X<Technology>`** implement `X`'s protocols. An adapter converts and calls; decisions stay in use cases.

## Folders

A target has a folder per kind, and `Tests` mirrors `Sources`:

```
Sources/
├── LoansCore/
│   ├── Models/                     Loan.swift, LoanStatus.swift
│   └── UseCases/BorrowBook/        BorrowBookUseCaseProtocol.swift, …Input.swift, …Error.swift
├── Loans/
│   ├── Models/                     models no caller sees
│   ├── Policies/                   LoanPolicy.swift
│   ├── Ports/                      a use case's ports
│   ├── Persistence/Loan/           Repository/LoanRepository.swift, LoanRepositoryError.swift; Commands/CreateLoanCommand.swift
│   ├── UseCases/BorrowBook/        BorrowBookUseCase.swift, BorrowBookUseCaseScope.swift
│   └── Workflows/
│       ├── ActivityOptions+Loans.swift
│       └── Loan/                   LoanWorkflow.swift, LoanActivities.swift, Ports/
├── LoansPostgres/
│   ├── PostgresLoansScope.swift
│   ├── Migrations/                 LoansMigrations.swift, CreateLoansTable.swift, …
│   ├── Persistence/Loan/           Repository/, Statements/, Loan+PostgresRow.swift
│   └── Workflows/Loan/             PostgresDatabase+LoanDatabase.swift
└── LoansResend/                    ResendLoanEmailSender.swift
```

- One top-level type per file, named for it. An extension that adds a concern is `Type+Concern.swift`.
- Every target sits directly in `Sources/`, so a module's targets are the ones that start with its name.

## Processes that span modules

A process that writes into several modules is a workflow in `Workflows`, which coordinates and owns no data:

```
Sources/
├── WorkflowsCore/UseCases/DeleteAccount/     the protocol, input and error the gateway calls
├── Workflows/
│   ├── UseCases/DeleteAccount/               checks the request and starts the workflow
│   └── Workflows/AccountDeletion/            AccountDeletionWorkflow.swift, AccountDeletionActivities.swift, Ports/
└── WorkflowsResend/                          the process's emails
```

- Each step is one activity that calls one module's use case through its `XCore` protocol: `DeleteCredentials`, then `DeleteUserLoans`, then `DeleteUser`. The module's use case holds the rules and its own transaction.
- A step is safe to repeat, so the process finishes however often it's interrupted.
- Order the steps so that stopping between any two leaves a state people can live with: credentials go first, so nobody signs in to a half-deleted account, and the user last, so a step that keeps failing leaves the account findable.
- A request that starts the process answers once the run has started. One that needs the result sends the run an update, which answers when its step is done.
- A process that writes into one module stays in that module, whatever it reads from others.

## Shared targets

A type moves here once a second module needs it:

| Target | Holds |
|---|---|
| `<Project>Core` | `UserIdentity`, `UserRole`, `UserIdentity.current`, `Authenticator`, `EmailAddress`, `OpaqueToken`, `Page` |
| `<Project>Postgres` | Those types' Postgres conversions, the database that binds the signed-in user, the error every repository shares, `PostgresClient.withClient` |
| `<Project>JWT` | The payload of the token a request carries, and the authenticator that reads one back |

## Naming

Names follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/). Type names spell `ID` (`FindUserByIDUseCase`), values `Id` (`userId`).

| Kind | Name | Example |
|---|---|---|
| Module | A noun for the area, unique among the package graph's products (`Logging`, `Authentication` and `Configuration` are taken) | `Loans` |
| Package, product, executable target | `<project>-server`, `<project>`, `<Project>` | `bookshelf-server`, `bookshelf`, `Bookshelf` |
| Use case | Its verb and noun; `List` a user's own, `ListAll` everyone's | `BorrowBook`, `ListLoans`, `ListAllLoans` |
| Use case types | `<UseCase>UseCase`, `…Protocol`, `…Input`, `…Error`, `…Scope` | `BorrowBookUseCaseInput` |
| Policy | `<Subject>Policy` | `LoanPolicy` |
| Repository and its adapter | `<Model>Repository`, `Postgres<Model>Repository` | `LoanRepository` |
| Command | The write's verb and noun | `CreateLoanCommand` |
| Port and its adapter | What it does; the technology, then the port's name | `PasswordHasher`, `BcryptPasswordHasher` |
| Workflow | The process; its container `<Process>Activities` | `LoanWorkflow`, `LoanActivities` |
