# Transport

How the gateway listens behind the edge, how it reaches the services it calls, and the root that builds both. The authority and what each hop proves are the **security** skill's.

## Upstream clients

The executable builds one `GRPCClient` per upstream service over mTLS, its transport built like any client's (the **grpc** skill's transports), with `ClientOTelTracingInterceptor` first (the **observability** skill's tracing) and `BearerPropagationInterceptor` applied to the descriptors the gateway calls ([the gateway's root](#the-gateways-root)).

- Propagation presents the caller's original token, as `BearerAuthenticationMiddleware` bound it, when a route identified a caller; a public route's call goes upstream anonymously.

## The edge

- Clients reach the gateway over TLS, terminated by the edge in front of it (a CDN or reverse proxy). The gateway listens for plain HTTP on its private interface; it never configures TLS for clients.
- Limits per client address are the edge proxy's, before a request reaches the gateway; limits per account are the owning service's.
- CORS is the gateway's, in `CORSMiddleware` first on the router, allowing the headers clients send, `Idempotency-Key` and `If-Match` among them, and exposing the ones they read, such as `ETag`. The API authenticates by bearer token alone, never a cookie, so it allows no credentials.

## The gateway's root

`Gateway/Serve/Serve.swift`:

```swift
// MARK: - Infrastructure
let jwtConfig = config.scoped(to: "jwt")
let authenticator = try await JWTAuthenticator<UserIdentity>(config: jwtConfig)
let propagation = BearerPropagationInterceptor<UserIdentity>()
…  // each upstream's transport, as in a service's Serve
let loansTracing = ClientOTelTracingInterceptor(serverHostname: loansHost, networkTransportMethod: "tcp")
let loansGRPCClient = GRPCClient(
    transport: loansTransport,
    interceptorPipeline: [
        .apply(loansTracing, to: .all),
        .apply(propagation, to: .services([Bookshelf_Loans_V1_LoanService.descriptor])),
    ]
)
…  // identityGRPCClient and catalogGRPCClient the same way

// MARK: - Composition
let identityClient = Bookshelf_Identity_V1_IdentityService.Client(wrapping: identityGRPCClient)
let bookClient = Bookshelf_Catalog_V1_BookService.Client(wrapping: catalogGRPCClient)
let loanClient = Bookshelf_Loans_V1_LoanService.Client(wrapping: loansGRPCClient)
let api = BookshelfAPI(
    authenticator: authenticator,
    identityClient: identityClient,
    bookClient: bookClient,
    loanClient: loanClient
)

// MARK: - Router
let cors = CORSMiddleware<BasicRequestContext>(…)  // the headers, methods and exposed headers clients use, as the edge gives them
let requestLogging = LogRequestsMiddleware<BasicRequestContext>(logLevel)
let router = Router(context: BasicRequestContext.self)
// First, so no middleware traces, measures or logs a probe.
router.get("health") { _, _ in HTTPResponse.Status.ok }
router.add(middleware: cors)
router.add(middleware: TracingMiddleware())
router.add(middleware: MetricsMiddleware())
router.add(middleware: ErrorMiddleware())
router.add(middleware: requestLogging)
api.addRoutes(to: router.group("v1"))

// MARK: - Hummingbird
let httpServerConfig = config.scoped(to: "http.server")
let applicationConfiguration = ApplicationConfiguration(reader: httpServerConfig)
let application = Application(router: router, configuration: applicationConfiguration, logger: logger)

// MARK: - Lifecycle
// loggingBackend.service, observability, certificateReloader, every upstream client, application
```

The gateway's root has the same Configuration, Logging and Observability sections as a service's (the **executable** skill's composition root). Its defaults hold `http.server.host` and `http.server.port`; Hummingbird's configuration reader comes from its `ConfigurationSupport` trait.
