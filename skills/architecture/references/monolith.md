# A modular monolith

The same architecture in one package and one executable: choosing it, what a module is, its package, how modules talk, where their data lives and how its processes scale. The examples are Bookshelf, the lending library in `SKILL.md`, built as one package, `bookshelf`.

## Contents
- Choosing the architecture
- A module
- The package
- How modules talk
- Data placement
- Processes
- The plan
- Moving a module into a service

## Choosing the architecture

A backend is microservices, a package and its processes per service, or a modular monolith, every module in one package and one executable. Which one is the plan's first answer, and the user's: the plan recommends one from what the project is, says why, and asks.

| Recommend | When |
|---|---|
| A modular monolith | One team builds and releases the whole backend, its boundaries are still being found, and no capability yet has to scale, deploy or fail apart from the rest |
| Microservices | Several teams release on their own schedules; a capability's load, release risk or compliance boundary sets it apart; or the organization already runs its backends as services |

- A new backend with none of the second row's facts starts as a modular monolith. A boundary drawn wrong there costs a moved folder; between services it costs a contract, a database and a deploy.
- Both scale out: a monolith's processes run as many replicas as their load needs ([processes](#processes)). What a monolith can't do is scale, release or fail one module apart from the others.
- The choice holds until a module meets a fact of the second row, and then that module moves ([moving a module into a service](#moving-a-module-into-a-service)).

## A module

A module is a service that shares its package and its processes with the others: a capability that owns its data and the rules over it ([splitting a system into services](system.md#splitting-a-system-into-services)). It's never a Swift module, which is a target. Every rule the skills state for a service holds for a module, and so do its targets, its Core, its database roles, its workflows and its events. What changes is where a service's rule names its package, its executable or a hop between processes:

| A service's | In a modular monolith |
|---|---|
| Package and repository, `<project>-<x>` | Its group of targets in the one package, `<project>` ([the package](#the-package)) |
| `<project>-core`'s products and `<project>-protos`' targets | Targets of the same package, under the same names |
| The gateway's package | The target `GatewayHTTP` in the package, with no executable of its own (the **hummingbird** skill's monolith) |
| Executable, `X` | One executable, `<Project>`, whose commands each run every module (the **executable** skill's monolith's roots) |
| Calls over mTLS to another's `XInternalService` | In-process gRPC, or direct calls ([how modules talk](#how-modules-talk)) |
| Postgres instance | Its database or its schema on the backend's instance ([data placement](#data-placement)) |
| Temporal namespace | The backend's one, with a task queue of its own (the **temporal** skill's namespaces and task queues) |
| Events' driver | In process, or a broker (the **events** skill's driver) |
| Configuration keys | The same keys under a scope named for it, `loans.postgres.host` (the **configuration** skill's keys) |
| Certificate and identity | None between modules; the process presents one only where it connects out (the **security** skill's trust model) |
| Image, CI and deploys | One image and one CI pipeline for the package (the **delivery** skill's package kinds) |

## The package

```
bookshelf/
├── Package.swift
├── PLAN.md
└── Sources/
    ├── Bookshelf/                  the executable: Bookshelf.swift, Configuration/, Database/, Serve/, Worker/, Migrate/
    ├── BookshelfAuthentication/, BookshelfPersistence/, BookshelfTransport/, BookshelfEvents/, BookshelfTesting/
    ├── IdentityProtos/, CatalogProtos/, LoansProtos/
    ├── IdentityCore/, IdentityPostgres/, IdentityGRPC/, IdentityValkey/, IdentityBcrypt/
    ├── CatalogCore/, CatalogPostgres/, CatalogGRPC/
    ├── LoansCore/, LoansPostgres/, LoansGRPC/, LoansResend/
    └── GatewayHTTP/
```

- One package, one `Package.swift` and one product, the executable `<project>`, whose target is `<Project>`. Every target sits directly in `Sources/`, so a module's targets are the ones that start with its name.
- A module's targets, their folders and what each imports are [a service's](packages.md#the-targets-of-a-service), and the shared targets hold what [the shared packages](system.md#the-shared-packages) hold. `<Project>Transport` keeps only the readers the process still uses, such as the token authenticator's.
- The manifest is the boundary. `package` access reaches every target of a package, so only a target's `dependencies` keep one module out of another: a module's target lists its own module's targets, the shared targets and the contracts its row allows, and never another module's target, but for `XClients` with direct calls ([how modules talk](#how-modules-talk)). CI's explicit import check refuses an import the manifest doesn't list (the **delivery** skill's gate), and `scripts/check_boundaries.sh` an import it shouldn't.
- Only the executable lists every module's targets. `GatewayHTTP` lists the contracts it routes to, or each module's XCore with direct calls, and never an adapter.
- A module isn't named for the project, since the executable's target is.
- Test targets are a service's, in the one package: `LoansCoreTests` (the **testing** skill's test targets).

`Package.swift` follows [the template](packages.md#packageswift-template), a module's targets together:

```swift
let package = Package(
    name: "bookshelf",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "bookshelf", targets: ["Bookshelf"])
    ],
    dependencies: [
        // … one requirement per library a target imports
    ],
    targets: [
        // MARK: Loans
        .target(
            name: "LoansCore",
            dependencies: [
                "BookshelfAuthentication",
                "LoansProtos",
                .product(name: "Events", package: "swift-events"),
                // …
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "LoansGRPC",
            dependencies: [
                "BookshelfAuthentication",
                "CatalogProtos",
                "IdentityProtos",
                "LoansCore",
                "LoansProtos",
                // …
            ],
            swiftSettings: swiftSettings
        ),
        // … LoansPostgres and LoansResend, then each other module, the shared targets and GatewayHTTP

        // MARK: Executable
        .executableTarget(
            name: "Bookshelf",
            dependencies: [
                // every target above, and what a service's executable lists
            ],
            swiftSettings: swiftSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
```

## How modules talk

The mechanisms are [a service's](system.md#how-services-talk): an answer now is a call to the owner, work that must happen eventually a workflow, a fact others react to an event. A person's request reaches `GatewayHTTP`, served by the same process. How a call crosses from one module to another is the plan's answer, one for the whole backend:

| | In-process gRPC | Direct calls |
|---|---|---|
| A module's surface | Its contract, `XService` and `XInternalService` in XGRPC, as a service's | In XCore: its use case protocols for `GatewayHTTP`, and `XInternalService`, a struct, for other modules |
| A caller in another module | Its Core port, implemented by the gRPC client in its XGRPC's `Clients/` | Its Core port, implemented in its `XClients` target over the owner's `XInternalService` |
| The HTTP API | `GatewayHTTP` over each contract's generated client, as the gateway's | `GatewayHTTP` over use case protocols |
| Targets | A service's | No `XGRPC`; `XProtos` only for a module with events, holding their messages, generated without clients or servers; `XClients` for a module that calls another |
| Moving a module into a service | Changes its transport | Writes its contract, its XGRPC and its callers' clients first |
| Recommend | When the plan expects a module to become a service: a second team, or a module whose load or release risk already stands out | When the backend is expected to stay one deployable |

In-process gRPC runs every contract over grpc-swift's in-process transport (the **grpc** skill's in process), so a module's code is a service's, file for file.

With direct calls, `XInternalService` stays what it is between services, the operations other modules may call, as a struct in the owner's XCore:

```swift
/// What other modules call of Catalog's books.
package struct BookInternalService: Sendable {
    private let getBookUseCase: any GetBookUseCaseProtocol

    package init(getBookUseCase: any GetBookUseCaseProtocol) {
        self.getBookUseCase = getBookUseCase
    }

    package func getBook(input: GetBookUseCaseInput) async throws(GetBookUseCaseError) -> Book {
        try await getBookUseCase(input: input)
    }
}
```

- It has the proto service's name (the **grpc** skill's naming) and a method per operation, named as its RPC would be, which takes the use case's input, throws its error and only forwards. An operation another module needs is added here first.
- The root builds it from use cases on the owner's internal database and hands it to the callers' adapters alone. Its use cases trust their input to name the user they act for ([contracts](system.md#contracts)), so no controller holds one, or a use case built for one.
- Its use cases read the user from their input alone. The caller's `OperationContext` is still bound across a direct call, and no longer is once the module moves.
- Nothing proves the caller: being the process's own code is the whole admission, and the root's wiring holds what a certificate holds between services. `scripts/check_boundaries.sh` refuses an `XInternalService` in `GatewayHTTP` and a use case protocol in `XClients`; no script sees which use case the root hands a controller.

A port to another module is implemented by a struct in `XClients`, the one target that imports another module's Core:

```swift
package import CatalogCore
package import LoansCore

/// `CatalogClient` over Catalog's `BookInternalService`, in the same process.
package struct InProcessCatalogClient: CatalogClient {
    private let bookInternalService: BookInternalService

    package init(bookInternalService: BookInternalService) {
        self.bookInternalService = bookInternalService
    }

    package func book(id: UUID) async throws -> LoansCore.Book? {
        do {
            let input = GetBookUseCaseInput(id: id)
            let book = try await bookInternalService.getBook(input: input)
            return LoansCore.Book(book)
        } catch {
            switch error {
            case .bookNotFound:
                return nil
            case .unknown:
                throw error
            }
        }
    }
}
```

- `XClients` imports its module's Core and the Core of each module it calls, and names only the owner's `XInternalService`, its inputs, errors and models, never a use case protocol.
- The adapter is the only translation between the two modules: it builds the owner's input from the port's arguments and answers in its own module's models and the port's errors, as a gRPC client does over Protobuf and statuses.
- A model both modules declare is qualified by its module, in the adapter and in its conversion, `Book+Catalog.swift`, named for the owner: `extension LoansCore.Book { init(_ book: CatalogCore.Book) }`.
- Its one `catch` switches over the owner's error: a case the port has a word for becomes that word or `nil`, and any other is thrown on as it is, as a gRPC client lets other statuses through (the **grpc** skill's clients for Core's ports).

Whichever the answer:

- A use case reaches another module only through a Core port, with what it knows of the other's data modeled in a folder named for the owner (`LoansCore/Catalog/`). No Core imports another module's target.
- Calls between modules form no cycle, and no module reads another's tables.
- No transaction covers two modules. A step that must also happen in another module is a workflow or an event, as between services, and a call to another module stays outside `withTransaction` ([transactions](transactions.md)).

## Data placement

Every module's data is on the backend's one Postgres instance per environment. Each module that stores data keeps its own owner and its own roles, as a service does ([data placement](system.md#data-placement)), and where its tables live is the plan's answer, one for the whole backend:

| | A database per module | A schema per module |
|---|---|---|
| Holds | `bookshelf_loans`, `bookshelf_catalog`, each admitting only its module's roles | One database, `bookshelf`, with a schema per module, `loans`, `catalog`, each usable only by its module's roles |
| Fits | A backend whose modules are expected to become services: a module's database moves as it is | A backend expected to stay one deployable: one database to back up, restore and observe |

- The code is the same under both: statements, policies and migrations name no schema, and each module's migrations keep their own history (the **persistence** skill's a module's data).
- No foreign key, join or view crosses two modules under either: a module holds another's id as a plain column.
- Short-lived values share one Valkey, each module under its own key prefix and ACL user (the **persistence** skill's Valkey).

## Processes

The executable has a service's commands, and each runs every module (the **executable** skill's monolith's roots):

| Command | Runs |
|---|---|
| `bookshelf serve` | The HTTP API and every module's use cases behind it |
| `bookshelf worker run` | Every module's background work: its Temporal worker, its relay and its event handlers |
| `bookshelf migrate` | Every module's migrations, each as its owner |

- Each scales by its replicas: `serve` with requests, `worker run` with background work, apart from each other, but for a worker on the Valkey driver (the **events** skill's driver).
- Nothing a request or a run depends on lives in a process's memory. What one replica starts another finishes, because every hand-off is a Postgres row, a Temporal run, a Valkey value or an outbox's event.
- One worker process runs every module's background work, so an event's publisher and its handlers always run together (the **events** skill's in process). A module whose background work must scale apart from the rest has met a reason to become a service.

## The plan

The plan is `PLAN.md` at the root of the one repository, from [the plan](system.md#the-plan)'s template, with these changes:

- Decisions opens with the architecture, how modules talk and where their data lives, each with the reason for the recommendation and the user's answer.
- Services lists the modules, and Package maps has one section, for the package: each module's targets, then the executable's commands.
- Contracts lists each module's RPCs by audience with in-process gRPC. With direct calls it lists each module's use cases by audience, the ones of its `XInternalService` with their callers.
- Operations asks for one platform, one image, one Postgres instance and one Temporal namespace, and for the events' driver only when a consumer is outside the backend.
- Build order:

```markdown
1. [ ] The package, its shared targets and its contracts: Start a project
2. [ ] The token issuer's module: Add a service
3. [ ] Each other module, before its callers, a line each: Add a service
4. [ ] GatewayHTTP: Add the gateway
5. [ ] Production: Prepare for production
```

A checklist's line on a service's package, executable, CI or deploy applies once, to the one package: a module adds its targets to `Package.swift` and its sections to the roots, and the package's CI is set up with its first module.

## Moving a module into a service

A module moves when it meets a reason in [choosing the architecture](#choosing-the-architecture), in these steps, each leaving the backend deployable:

1. With direct calls, give the module its contract and its XGRPC, each `XInternalService` in its Core becoming the proto service of its name and each method its RPC, and its callers gRPC clients in place of their `XClients` adapters, still in process.
2. Move the shared targets into `<project>-core` and `<project>-protos`, released, when the first module moves.
3. Move the module's targets into `<project>-<x>`, with an executable whose roots are the module's sections of the monolith's.
4. Give the monolith's roots a client of it over mTLS in place of the in-process one, and remove its sections from them.
5. Give it a driver in place of the in-process publisher, when an event crosses the new boundary.

Its Core and its Postgres target don't change. Moving its data to another instance is never inferred: finish the steps above and ask the user ([splitting a system into services](system.md#splitting-a-system-into-services)).
