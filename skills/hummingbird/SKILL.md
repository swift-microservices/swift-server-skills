---
name: hummingbird
description: Builds Hummingbird HTTP APIs for Swift servers. Use when adding or changing a route, an OpenAPI operation, a request context or tier, a controller, problem-details errors or a breaking change to the API. Builds on swift-openapi-generator, as the gateway in front of gRPC services. Not for iOS or macOS app networking. Applies even when the user only says endpoint or REST.
---

# Hummingbird

## Purpose

Decides the shape of the public HTTP API, built on Hummingbird: the gateway's package, its OpenAPI document and generated types, request contexts and tiers, the router, controllers, conversions, errors, versions, upstream clients and the edge. Which services sit behind it and what they own are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `BookshelfAPI`, `LoanController`, the request contexts and `ErrorMiddleware` in `bookshelf-gateway`.

## Naming

| Kind | Name | Example |
|---|---|---|
| Gateway | Targets `GatewayHTTP`, `Gateway`; router builder `<Project>API`; `<Resource>Controller` per resource; `IdentityRequestContext`, `AdministratorRequestContext` | `BookshelfAPI`, `LoanController` |

## Troubleshooting

- A route whose bearer token isn't an access token, such as a refresh token, sits in the no-caller tier, since the bearer middleware refuses a token it can't verify ([request contexts and tiers](references/gateway.md#request-contexts-and-tiers)).

## Prerequisites

- The **architecture** skill, whose packages and stack this skill builds on; the **executable** skill, whose command and root sections the gateway's root follows; the **delivery** skill, whose Verify ends every change; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- Client SDKs and frontends are outside this skill, as the **architecture** skill's out of scope lists.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [gateway.md](references/gateway.md) | A route or its breaking change, a request context, controller or error mapping |
| [transport.md](references/transport.md) | The gateway's upstream clients, the edge in front of it, CORS |

## Instructions

Copy the task's checklist below into the final response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. A route added with an operation follows the **architecture** skill's Add an operation, whose gateway line reads [gateway.md](references/gateway.md)'s OpenAPI types, request contexts and tiers, controllers, conversions and errors. The `.md` files a checklist names are in `references/`.

### Add the gateway

The public HTTP API.

```
- [ ] Package <project>-gateway (the architecture skill's gateway package)
- [ ] GatewayHTTP: openapi.yaml first, then each route's tier, controller, conversions and errors (gateway.md)
- [ ] Gateway: its command and Serve root (transport.md#the-gateways-root)
- [ ] GatewayHTTPTests over mocks (the testing skill)
- [ ] The delivery skill's Set up CI/CD, as a service
- [ ] The delivery skill's Verify
```
