# Transport

Interceptors, the gRPC clients that implement Core's ports, the transports both sides build, and a modular monolith's in-process transport.

## Interceptors

`ServerOTelTracingInterceptor` comes first on every `XService` and `XInternalService` descriptor, and `ClientOTelTracingInterceptor` first in every client (the **observability** skill's tracing). The others apply to the person-facing descriptors only, as the **executable** skill's composition root wires them:

- `BearerAuthenticationInterceptor` proves a bearer token if there is one and binds the principal; an invalid token ends the call as `unauthenticated` before the handler runs, and a missing one continues unbound.
- `UserSettingsInterceptor` follows it in a service with tenant tables (the **persistence** skill's binding the tenant).
- `XInternalService` descriptors carry neither: mutual TLS proved the calling process (the **security** skill's mutual TLS).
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
        } catch let error as RPCError where error.code == .unavailable {
            throw CatalogClientError.unavailable
        }
    }
}
```

- It translates the statuses a use case or an activity acts on into the port's error (the **architecture** skill's errors); any other error propagates unchanged, so the use case that logs it logs its cause.
- A list that shows another service's data for each item reads it in one call, never a call per item. The owner's internal contract offers a batch read, `BatchGetBooks`, which takes `ids` up to the list's maximum page size and returns the books it found; the port reads `books(ids: Set<UUID>) async throws -> [UUID: Book]`, and an id with no book is absent from the dictionary.
- `notFound` on a lookup becomes `nil`, matching the port's optional.
- The response conversion (`Book+Protobuf.swift` in `Clients/Protobuf/`) throws on a malformed message, such as an id that isn't a UUID.

## Transports

The executable builds the server's and each client's transport over `<Project>Transport`'s mTLS security (the **security** skill's mutual TLS), with the transport's default configuration, as the **executable** skill's composition root shows:

- Each call chain has one owner of retries: Temporal for activities, and the app calling the public API, with an idempotency key, for public creates. A client neither retries nor hedges.
- A client's host resolves to every replica of the upstream, never to one virtual address in front of them, as the platform's reference names it (the **delivery** skill), and the upstream's certificate names it. Its `ServiceConfig(loadBalancingConfig: [.roundRobin])` balances across those addresses.
- One long-lived `GRPCClient` per upstream process, shared by every port and handler that calls it, runs in the `ServiceGroup`. `GRPCServiceLifecycle` makes `GRPCServer` and `GRPCClient` services.

## In process

A modular monolith whose modules talk over in-process gRPC (the **architecture** skill's how modules talk) runs every contract on grpc-swift's `InProcessTransport`, from `GRPCInProcessTransport`, as the **executable** skill's monolith's roots build it:

- A process has one transport, one `GRPCServer` on its server half holding every module's services, and one `GRPCClient` on its client half, which `GatewayHTTP` and every module's port clients share.
- Interceptors apply by descriptor, as between processes: bearer authentication and `UserSettingsInterceptor` on the server's person-facing descriptors, and `BearerPropagationInterceptor` on the same descriptors of the client, so a call to an `XInternalService` carries no token.
- The transport has no TLS, no certificate and no address: only the process's own code reaches it, which is the whole admission of an `XInternalService`.
- A contract, a handler, a conversion and a port's client are a service's, unchanged. A message is still serialized on every call, which keeps each contract honest until its module moves.

