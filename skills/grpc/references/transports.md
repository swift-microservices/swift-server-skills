# Transports

Interceptors, the gRPC clients that implement Core's ports, and the transports both sides build.

## Interceptors

`InternalCallerInterceptor` comes first on every server, applied to every service (`.all`), so it refuses an unlisted caller of an internal RPC before anything runs (the **architecture** skill's mutual TLS). `ServerOTelTracingInterceptor` follows on every `XService` and `XInternalService` descriptor, and `ClientOTelTracingInterceptor` comes first in every client (the **architecture** skill's observability). The others apply to the person-facing descriptors only, as the **architecture** skill's composition root wires them:

- `BearerAuthenticationInterceptor` proves a bearer token if there is one and binds the principal; an invalid token ends the call as `unauthenticated` before the handler runs, and a missing one continues unbound.
- `UserSettingsInterceptor` follows it in a service with tenant tables (the **persistence** skill's binding the tenant).
- `XInternalService` descriptors carry neither: `InternalCallerInterceptor` admitted their callers.
- Clients a service uses to reach other services' internal RPCs carry only the tracing interceptor. Forwarding the caller's token with `BearerPropagationInterceptor` is the gateway's (the **hummingbird** skill's upstream clients).

## Clients for Core's ports

A port to another service is implemented by a struct in XGRPC's `Clients/`, generic over the transport, wrapping the generated client of the other service's internal contract:

```swift
/// `CatalogClient` over Catalog's internal contract, as this process, proved by its certificate.
package struct GRPCCatalogClient<Transport: ClientTransport>: CatalogClient {
    private let client: Bookshelf_Catalog_V1_BookInternalService.Client<Transport>

    package init(client: GRPCClient<Transport>) {
        self.client = Bookshelf_Catalog_V1_BookInternalService.Client(wrapping: client)
    }

    package func book(id: UUID) async throws -> Book? {
        do {
            let request = Bookshelf_Catalog_V1_GetBookRequest.with {
                $0.id = id.uuidString.lowercased()
            }
            let response = try await client.getBook(request)
            return try Book(response)
        } catch let error as RPCError where error.code == .notFound {
            return nil
        } catch let error as RPCError where error.code == .unavailable || error.code == .deadlineExceeded {
            throw CatalogClientError.unavailable
        }
    }
}
```

- It translates only the statuses a use case acts on; any other error propagates unchanged, so the use case that logs it logs its cause.
- A list that shows another service's data for each item reads it in one call, never a call per item. The owner's internal contract offers a batch read, `BatchGetBooks`, which takes `ids` up to the list's maximum page size and returns the books it found; the port reads `books(ids: Set<UUID>) async throws -> [UUID: Book]`, and an id with no book is absent from the dictionary.
- `notFound` on a lookup becomes `nil`, matching the port's optional.
- The response conversion (`Book+Protobuf.swift` in `Clients/Protobuf/`) throws on a malformed message, such as an id that isn't a UUID or an unset field the domain needs, rather than inventing a value.

## Transports

The executable builds the server's and each client's transport from `<Project>Transport`'s readers (the **architecture** skill's mutual TLS), as the **architecture** skill's composition root shows:

- Each call chain has one owner of retries: Temporal for activities, and the app calling the public API, with an idempotency key, for public creates. A client neither retries nor hedges, and a port call inside an activity never retries on its own.
- A client's host resolves to every replica of the upstream, never to one virtual address in front of them, as the platform's reference names it (the **delivery** skill), and the upstream's certificate names it. Its `ServiceConfig` balances `.roundRobin` across those addresses and waits for a ready connection within the call's deadline.
- Every call has a deadline, from the client's `ServiceConfig`, or from `CallOptions` with its own `timeout` for a method that needs a tighter bound, and the server bounds each connection's age and concurrent calls, all read from the scope's configuration (the **architecture** skill's configuration).
- One long-lived `GRPCClient` per upstream process, shared by every port and handler that calls it, runs in the `ServiceGroup`. `GRPCServiceLifecycle` makes `GRPCServer` and `GRPCClient` services.
