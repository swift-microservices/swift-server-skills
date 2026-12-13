# The API

## Contents
- The OpenAPI document
- The routes
- Contexts
- Controllers
- Conversions
- Errors
- Middleware
- Changing a released route

## The OpenAPI document

`openapi.yaml` describes every `/v1` route, and clients generate from it, so it changes before the code does. The generator makes the schema types only; the routes are Hummingbird's:

```yaml
generate:
  - types
accessModifier: package
namingStrategy: idiomatic
```

- `operationId` reads as the call: `borrowBook`, `listAllLoans`.
- Every operation has a `security` entry, `[]` for anyone and `[{bearerAuth: []}]` otherwise, its success responses, and `default`, the shared `Problem` response. A status a client handles apart is listed too.
- A schema is named for its use: `BorrowBookRequest`, `LoanResponse`, and `AdminLoanResponse` where an administrator sees more.

## The routes

`API` takes the authenticator and every controller, and registers them by audience:

```swift
package func addRoutes(to router: Router<BasicRequestContext>) {
    healthController.addPublicRoutes(to: router.group("health"))

    let v1 = router.group("v1")

    // MARK: - Anyone
    authController.addPublicRoutes(to: v1.group("auth"))
    booksController.addPublicRoutes(to: v1.group("books"))

    // MARK: - Signed-in users
    let users =
        v1
        .group(context: IdentityRequestContext.self)
        .add(middleware: BearerAuthenticationMiddleware(authenticator: authenticator))
        .group(context: UserRequestContext.self)
        .add(middleware: UserIdentityMiddleware())
        // The router has one too, for visitors; what this one logs names the user.
        .add(middleware: ErrorMiddleware())

    loansController.addUserRoutes(to: users.group("loans"))

    // MARK: - Administrators
    let administrators = users.group("admin", context: AdministratorRequestContext.self)
    loansController.addAdministratorRoutes(to: administrators.group("loans"))
}
```

## Contexts

```swift
/// A signed-in caller, as the user their token names.
package struct UserRequestContext: ChildRequestContext {
    package var coreContext: CoreRequestContextStorage
    package let identity: UserIdentity

    package init(context: IdentityRequestContext) throws {
        guard let identity = context.identity else {
            throw HTTPError(.unauthorized, message: "Authentication is required.")
        }
        self.coreContext = context.coreContext
        self.identity = identity
    }
}
```

`IdentityRequestContext` is where the bearer middleware puts the user it verified, and no handler runs in it. `AdministratorRequestContext` is made from `UserRequestContext` the same way, and throws `.forbidden` unless the role is `.admin`.

## Controllers

- One controller per resource, a struct holding the use case protocols behind its routes. A route belongs to the resource it answers with.
- A handler calls one use case. An answer that needs two modules' data is one use case's to assemble.
- The subject is `context.identity`. An id in a path comes from `context.parameters.require("id", as: UUID.self)`.
- Statuses: `201` with `EditedResponse` for a create, `202` when the work finishes later, `204` with nothing to return, and `200` otherwise.

## Conversions

Every type has a file, `BorrowBookRequest+Core.swift` or `LoanResponse+Core.swift`:

```swift
extension Components.Schemas.LoanResponse: ResponseCodable {
    init(_ loan: Loan) {
        self.init(
            id: loan.id.uuidString.lowercased(),
            …
        )
    }
}

extension ListLoansUseCaseInput {
    init(_ query: Parameters) throws {
        let page = try query.page()
        let pageSize = try query.pageSize()
        self.init(page: page, pageSize: pageSize)
    }
}
```

- A request's conversion refuses what isn't valid on the wire, such as an id that isn't a UUID, with `400`. What the business refuses is the use case's error.
- A response's conversion can't fail, so the handler's `do` throws the use case's error alone.
- A paged list answers `PaginatedResponse(items, pagination:)`: the items as a JSON array, and `X-Page`, `X-Page-Size`, `X-Total-Count` and `X-Total-Pages`.

## Errors

Every failure is RFC 9457 problem details, `application/problem+json`, which `ErrorMiddleware` makes:

| Thrown | Answer |
|---|---|
| `HTTPError`, from a handler, a context or Hummingbird | Its status, with its message as `detail` |
| A `Problem`, from a handler | As it is, with the `type` a client acts on |
| Anything else, such as a use case's `.internal` | `500` with no detail, and one `error` log line with the cause |

- A handler names a client's mistake in a sentence written for them, and rethrows `.internal`.
- A `Problem` gets an absolute `type` URI and its own `title` only when a client must tell it apart from others with its status.
- An anonymous answer reveals nothing about whose account exists (the **authentication** skill).

## Middleware

The router's, in order: `CORSMiddleware`, `TracingMiddleware`, `MetricsMiddleware`, `ErrorMiddleware`, `LogRequestsMiddleware`. A middleware does only what every request needs.

`UserIdentityMiddleware` binds the signed-in user to the request's task: into `OperationContext.userIdentity`, which the database reads for row-level security, and into the logger's metadata as `userId`.

```swift
var operationContext = OperationContext.current
operationContext.userIdentity = context.identity

return try await OperationContext.withContext(operationContext) {
    try await withLogger(mergingMetadata: ["userId": "\(context.identity.userId.uuidString.lowercased())"]) { _ in
        try await next(request, context)
    }
}
```

TLS ends at the edge in front of the process, which also limits requests per IP address.

## Changing a released route

- `/v1` changes only in ways a client built against it ignores: a new route, an optional request field, a new response field.
- Any other change is a new route beside the old one, under its own path or `/v2`. The old one is `deprecated: true` in `openapi.yaml`, served by the current use cases, and deleted once the logs show no calls.
- CI compares the document with the base branch's and fails on a break.
