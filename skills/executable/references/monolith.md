# A monolith's roots

A modular monolith's one executable (the **architecture** skill's monolith) has a service's commands, and each root runs every module: a service's sections in a service's order ([roots.md](roots.md)), with a mark per module inside Infrastructure and Composition. `Serve/Serve.swift` of `Bookshelf`, over in-process gRPC:

```swift
// MARK: - Infrastructure
let jwtConfig = config.scoped(to: "jwt")
let authenticator = try await JWTAuthenticator<UserIdentity>(config: jwtConfig)
…  // temporalClient, once, from the root's temporal scope, as a service's root builds it

// MARK: Catalog
let catalogConfig = config.scoped(to: "catalog")
let catalogPostgresConfig = catalogConfig.scoped(to: "postgres")
…  // catalogPostgresClient, as a service's root builds it

// MARK: Loans
let loansConfig = config.scoped(to: "loans")
…  // loansPostgresClient and loansInternalPostgresClient the same way
let loansTemporalConfig = loansConfig.scoped(to: "temporal")
let loansTaskQueue = try loansTemporalConfig.requiredString(forKey: "worker.taskqueue")

// MARK: In process
let serverConfig = config.scoped(to: "grpc.server")
let serverHostname = try serverConfig.requiredString(forKey: "hostname")
let transport = InProcessTransport()
let clientTracing = ClientOTelTracingInterceptor(serverHostname: serverHostname, networkTransportMethod: "inproc")
let propagation = BearerPropagationInterceptor<UserIdentity>()
let grpcClient = GRPCClient(
    transport: transport.client,
    interceptorPipeline: [
        .apply(clientTracing, to: .all),
        .apply(
            propagation,
            to: .services([
                Bookshelf_Catalog_V1_BookService.descriptor,
                Bookshelf_Loans_V1_LoanService.descriptor,
            ])
        ),
    ]
)

// MARK: - Composition
// MARK: Catalog
…  // catalogDatabase, Catalog's use cases, bookService and bookInternalService

// MARK: Loans
let loansDatabase = PostgresDatabase<PostgresLoansScope>(client: loansPostgresClient, logger: logger)
let catalogClient = GRPCCatalogClient(client: grpcClient)
…  // Loans' use cases and loanService, as a service's root builds them

// MARK: - gRPC
…  // serverTracing, bearerAuthentication and userSettings, as a service's root builds them
let server = GRPCServer(
    transport: transport.server,
    services: [bookService, bookInternalService, loanService],
    interceptorPipeline: [
        …  // each interceptor on the descriptors a service's root applies it to
    ]
)

// MARK: - Router
let bookClient = Bookshelf_Catalog_V1_BookService.Client(wrapping: grpcClient)
let loanClient = Bookshelf_Loans_V1_LoanService.Client(wrapping: grpcClient)
…  // api, the router and its middleware, as the gateway's root builds them

// MARK: - Hummingbird
…

// MARK: - Lifecycle
// observability, the Temporal reloader, each module's database clients, temporalClient,
// server, grpcClient, application
```

- A module's sections read its scope and build what its service's root would, under names that carry the module's (`loansPostgresClient`, `loansTaskQueue`). What the process has once comes before the first module: the authenticator, and the Temporal client (the **temporal** skill's namespaces and task queues).
- The in-process server comes before its client and the application last, so the application drains first, then the client, then the server.
- `grpc.server.hostname` names the process for the tracing interceptors, whose network transport is `inproc`; the server has no address.
- With direct calls there is no In process and no gRPC section: Composition builds each module's use cases, an owner before its callers, then its `XInternalService` from the ones on its internal database, each `XClients` adapter over its owner's `XInternalService`, then the controllers (the **hummingbird** skill's monolith).
- `Worker/Run.swift` builds each module's worker database and system use cases, the Events section (the **events** skill's in process), and a `TemporalWorker` per module with workflows, its relays and workers last in the one `ServiceGroup`. It adds an in-process server and client, with the tracing interceptors alone, only for the `XInternalService`s its activities and event handlers call.
- `Migrate/Migrate.swift` applies each module's migrations on a client of that module's owner, one module after another, and exits non-zero at the first failure.
