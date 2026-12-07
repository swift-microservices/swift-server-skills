# Conventions

The names of a system's services, packages, targets and products, and the folder each file goes in. A use case and its models are named in [models.md](models.md#naming), and each sibling names what it owns in its own Naming section: the **grpc** skill a contract's services and RPCs, the **persistence** skill roles, tables and keys, the **temporal** skill workflows, the **events** skill topics, the **hummingbird** skill the gateway's types, and the **configuration** skill keys.

## Contents
- Naming
- Folders
- Files

## Naming

`X` is a service's name in UpperCamelCase (`Loans`), `x` its lowercase form (`loans`). Before a type's suffix, `X` stands for what the type is named after, `<Operation>`, `<Resource>` or `<Process>`, as each sibling's Naming spells it out: `XUseCase` is `<Operation>UseCase` (`BorrowBookUseCase`), `XRepository` `<Resource>Repository` (`LoanRepository`), `XService` `<Resource>Service` (`LoanService`). `<Project>` and `<project>` are the project's (`Bookshelf`, `bookshelf`), and `<owner>` is the GitHub account that owns its repositories. Names follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/), with an initialism in one case (`userID`, `ActiveLoansByUserIDStatement`, `baseURL`, `XGRPC`).

| Kind | Name | Example |
|---|---|---|
| Service | A noun for the capability, whose targets are unique in the package graph ([naming a service](system.md#naming-a-service)) | `Identity`, `Catalog`, `Loans` |
| Service package and repository | `<project>-<x>`, lowercase; the gateway's `<project>-gateway` | `bookshelf-loans`, `bookshelf-gateway` |
| Shared packages | `<project>-core`, `<project>-protos` | `bookshelf-core` |
| A modular monolith's package | `<project>`, with the executable target `<Project>` and the product `<project>` ([a modular monolith](monolith.md#the-package)) | `bookshelf`, `Bookshelf` |
| The plan's repository | `<project>-plan`, the plan its `README.md` | `bookshelf-plan` |
| Service targets | `XCore`, `XPostgres`, `XGRPC`, `XValkey`, `X<Provider>`; the executable `X`; tests the target's name + `Tests`; `XClients` in a modular monolith with direct calls | `LoansGRPC`, `LoansResend`, `LoansCoreTests`, `LoansClients` |
| `<project>-core` products | `<Project>Authentication`, `<Project>Persistence`, `<Project>Transport`, `<Project>Events`, `<Project>Testing`; tests the product's name + `Tests` | `BookshelfTransport`, `BookshelfAuthenticationTests` |
| Contract target | `XProtos`, one per service in `<project>-protos` | `LoansProtos` |
| Conversion files | `Type+Protobuf.swift`, `Type+PostgresRow.swift`, `Type+PostgresDecodable.swift`, `Type+ConfigReader.swift`; in the gateway `Type+RPC.swift` | `Loan+Protobuf.swift`, `LoanResponse+RPC.swift` |

## Folders

| Target | Folders |
|---|---|
| XCore | A folder per area (`Loans/`) with its models and policy, `Repository/` with the repositories, their `XRepositoryError`s and `<Resource>Query` types, `Repository/Commands/`, `UseCases/<Name>/`; `Workflows/<WorkflowName>/` with the workflow, its activity container and `ActivityOptions+X.swift`, and a shared container, a payload type two workflows share, and `XSchedules.swift` directly in `Workflows/`; `Events/`, flat, with a file per event handler and per event's encoding (`Event+<Resource>Event.swift`), and `Protobuf/` for the events' conversions; a folder per service whose data it knows, named for that service (`Catalog/`), with the models of that data; `Ports/` for the protocols of what the service needs from other systems and their error enums only; `Paging/` for the page types; a folder named for a concept two areas share, beside `Paging/`, with its value types, such as Identity's `Tokens/` for the `OpaqueToken` its email verification and refresh tokens both use, while a type one area uses stays in that area; in a modular monolith with direct calls, `<Resource>InternalService.swift` in its resource's area |
| XPostgres | `Scopes/`, `Repositories/<Area>/`, `Statements/<Area>/` with `Type+PostgresRow.swift`, `Extensions/` with `Type+PostgresDecodable.swift`, `Migrations/<Area>/` for the area's own tables and policies, `Migrations/Role/`, `Migrations/XMigrations.swift` for their order and `Migrations/XIndexes.swift` for the indexes built concurrently |
| XGRPC | A folder per proto service's resource (`Loans/`) with `XService`, `XInternalService` and `Protobuf/`; a `Protobuf/` at the target's root for what several of them convert (`PageSize.swift`, `PageInfo+Protobuf.swift`); `Clients/` with `Clients/Protobuf/` |
| XValkey, X<Provider>, XClients | Flat, one file per type |
| X (executable) | `X.swift` (`@main`), `Configuration/`, `Database/Migrations.swift`, `Serve/Serve.swift`, `Worker/Worker.swift`, `Worker/Run.swift`, `<Command>/<Command>.swift` for a short-lived command |

A test target's folders are the **testing** skill's, and the gateway's the **hummingbird** skill's package.

## Files

- One type per file, named for the type. A type's small nested types stay in its file: a workflow's `Input`, an activity container's inputs.
- An extension that adds a concern to a type is `Type+Concern.swift`.
- A use case's five files, four when it takes no input, sit together in `UseCases/<Name>/`.
- An area is a resource of Core's with its own repository. XPostgres mirrors Core's areas, and a table that has no repository of its own sits in the area whose repository reads it.
