# In a modular monolith

The HTTP API of a modular monolith (the **architecture** skill's monolith): the same `GatewayHTTP`, as a target of the one package, served by the process that runs the modules. What this file doesn't change is as [gateway.md](gateway.md) and [transport.md](transport.md) give it.

## The target

- `GatewayHTTP` is a target of the monolith's package, with the gateway's folders, and has no executable of its own: the monolith's `serve` builds the router and runs Hummingbird's `Application` beside the modules (the **executable** skill's monolith's roots).
- It owns the HTTP contract and no tables, rules or use cases, as the gateway does, and it's the only way in: no module listens on the network.
- The router's middleware, CORS, health and the edge are the gateway's.

## Over in-process gRPC

`GatewayHTTP` is the gateway's, file for file: controllers over each contract's generated client, `+RPC` conversions and `ErrorMiddleware` over `RPCError`. The root hands `BookshelfAPI` clients that wrap the process's one in-process `GRPCClient` (the **grpc** skill's in process).

## Over direct calls

With direct calls, `GatewayHTTP` links each module's XCore in place of its contract, with no `GRPCCore` or `SwiftProtobuf`, and a controller holds the use case protocols behind its resource:

```swift
/// The `/v1/loans` resource, over Loans' use cases.
package struct LoanController: Sendable {
    private let borrowBookUseCase: any BorrowBookUseCaseProtocol
    …

    private func borrowBook(
        request: Request,
        context: IdentityRequestContext
    ) async throws -> EditedResponse<Components.Schemas.LoanResponse> {
        let subject = try context.requireIdentity()
        let idempotencyKey = try request.headers.requireIdempotencyKey()
        let body = try await request.decode(as: Components.Schemas.BorrowBookRequest.self, context: context)
        let input = try BorrowBookUseCaseInput(body, idempotencyKey: idempotencyKey)

        do {
            let loan = try await borrowBookUseCase(subject: subject, input: input)
            let response = Components.Schemas.LoanResponse(loan)
            return EditedResponse(status: .created, response: response)
        } catch {
            switch error {
            case .invalidIdempotencyKey:
                throw HTTPError(.badRequest, message: "A valid idempotency key is required.")
            case .bookNotFound:
                throw HTTPError(.notFound, message: "The book was not found.")
            case .loanLimitReached:
                throw HTTPError(.conflict, message: "The loan limit has been reached.")
            case .idempotencyConflict:
                throw HTTPError(.unprocessableContent, message: "The idempotency key was used to borrow another book.")
            case .alreadyBorrowed:
                throw HTTPError(.conflict, message: "The member already has this book on loan.")
            case .catalogUnavailable:
                throw HTTPError(.serviceUnavailable)
            case .unknown:
                throw HTTPError(.internalServerError)
            }
        }
    }
}
```

- A handler is the **grpc** skill's handler, answering in HTTP: it converts the request before the `do`, and its one `catch` switches over the use case's error, a `case` per case and no `default`. The subject is `context.requireIdentity()` in the caller tier and `context.identity` in the administrators'.
- A case answers the status its RPC code would map to in [errors](gateway.md#errors), with a message written for clients, and a server error answers its status alone. `ErrorMiddleware` has no `catch` for `RPCError`, and the target has no `HTTPResponse.Status+RPCError.swift` or `UpstreamValueError`.
- Conversions are `XRequest+Core.swift` and `XResponse+Core.swift`, in the gateway's folders. A request's builds the use case's input from the body, answering `400` for a value that isn't valid on the wire, such as an id that isn't a UUID. A response's is total, since a throwing call in the `do` would leave the `catch` an untyped error.
- A paged list's default and maximum page size are constants in `Schemas/Shared/PageSize.swift`, which the request's conversion applies as the **grpc** skill's lists and pages do, since no handler follows it.
- The root builds each controller from its module's use cases, and `BookshelfAPI` takes the controllers with the authenticator.
- `UserSettingsMiddleware` follows `BearerAuthenticationMiddleware` on the same group where a module has tenant tables, so `GatewayHTTP` links `<Project>Persistence` (the **persistence** skill's binding the tenant).
- A handler still makes one call, to one module: an answer that needs another module's data is the owning module's to assemble, through its port.
