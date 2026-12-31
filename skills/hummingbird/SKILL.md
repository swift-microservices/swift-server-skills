---
name: hummingbird
description: Builds Hummingbird HTTP APIs for Swift servers. Use when adding or changing a route, an OpenAPI operation, a request context, a controller, a middleware, a paged list, problem-details errors or a breaking change to the API. Builds on swift-openapi-generator for the schema types, with controllers over each module's use case protocols. Not for iOS or macOS app networking. Applies even when the user only says endpoint or REST.
---

# Hummingbird

`Gateway` is the HTTP API: one target, over every module's `XCore`, which the executable serves. It turns a request into a use case's input and the answer into a response, and decides nothing.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift, and the **architecture** skill when the use case behind the route is new.
- After the conversation is compacted, load this skill again.

## The target

```
Sources/Gateway/
├── openapi.yaml, openapi-generator-config.yaml
├── API.swift                       the routes, by who may reach them
├── Contexts/                       IdentityRequestContext, UserRequestContext, AdministratorRequestContext
├── Controllers/                    one per resource: LoansController.swift
├── Middlewares/                    BearerAuthenticationMiddleware.swift, ErrorMiddleware.swift, UserIdentityMiddleware.swift
└── Schemas/
    ├── Requests/                   BorrowBookRequest+Core.swift, Parameters+Paging.swift
    └── Responses/                  LoanResponse+Core.swift, PaginatedResponse.swift, Problem.swift
```

## Who may reach a route

Reaching a handler through its context is the proof of who is asking:

| Audience | Context | A request without it |
|---|---|---|
| Anyone | `BasicRequestContext` | |
| A signed-in user | `UserRequestContext`, whose `identity` isn't optional | `401` |
| An administrator | `AdministratorRequestContext`, its child | `403` |

A controller registers each audience's routes apart: `addPublicRoutes(to:)`, `addUserRoutes(to:)` and `addAdministratorRoutes(to:)`. The use case checks the role again, since it holds the rule.

## Routes

- Paths name resources, and methods do plain reads and writes: `GET /loans`, `PATCH /account`. Any other step is a `POST` to a verb under the resource: `POST /loans/{id}/return`, and `POST /x` then `POST /x/confirm` for an emailed flow.
- Administrators' routes are `/admin/<resource>`. Filters are query parameters.
- Everything clients call is under `/v1`. `GET /health` is outside it.
- A list is paged by number, 50 items by default and 100 at most.

## Examples

A handler decodes, binds `input`, then in one `do` calls the use case and converts. Its `catch` switches over every code:

```swift
private func borrowBook(
    request: Request,
    context: UserRequestContext
) async throws -> EditedResponse<Components.Schemas.LoanResponse> {
    let body = try await request.decode(as: Components.Schemas.BorrowBookRequest.self, context: context)
    let input = try BorrowBookUseCaseInput(body)
    do {
        let loan = try await borrowBookUseCase(subject: context.identity, input: input)
        let response = Components.Schemas.LoanResponse(loan)
        return EditedResponse(status: .created, response: response)
    } catch {
        switch error.code {
        case .bookNotFound:
            throw HTTPError(.notFound, message: "No book has this id.")
        case .loanLimitReached:
            throw HTTPError(.conflict, message: "You have as many loans as you may hold.")
        case .alreadyBorrowed:
            throw HTTPError(.conflict, message: "You already have this book on loan.")
        case .internal:
            throw error
        }
    }
}
```

## Checklists

### Add a route

```
- [ ] openapi.yaml: the operation, its schemas and its security (api.md#the-openapi-document)
- [ ] The controller: its route in its audience's method, and the handler (api.md#controllers)
- [ ] The conversions, in Schemas/ (api.md#conversions)
- [ ] API.swift, for a new controller, and the executable's root that builds it (api.md#the-routes)
- [ ] A change to a released route only as api.md#changing-a-released-route allows
- [ ] Tests: each status, over stubbed use cases (the testing skill)
- [ ] The delivery skill's Verify
```

## Gotchas

- A route whose bearer is a refresh token is public: the bearer middleware refuses any token it can't verify.
- A webhook's signature covers the raw body, so its handler reads the body before anything decodes it.
- A browser reads `Access-Control-Expose-Headers` from the response itself, so a paged response sets it; `CORSMiddleware` sends it on the preflight alone.

## References

| Reference | Read when |
|---|---|
| [api.md](references/api.md) | The OpenAPI document, contexts, controllers, conversions, errors, middleware, a breaking change |
