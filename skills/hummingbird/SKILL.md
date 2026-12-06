---
name: hummingbird
description: Builds Hummingbird HTTP APIs for Swift servers. Use when adding or changing a route, an OpenAPI operation, a request context or tier, a controller, problem-details errors or a breaking change to the API. Builds on swift-openapi-generator, as the gateway in front of gRPC services. Not for iOS or macOS app networking. Applies even when the user only says endpoint or REST.
---

# Hummingbird

## Purpose

Decides the shape of the public HTTP API, built on Hummingbird: the gateway's package, its OpenAPI document and generated types, request contexts and tiers, the router, controllers, conversions, errors, versions, upstream clients and the edge, and the same API inside a modular monolith. Which services sit behind it and what they own are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `BookshelfAPI`, `LoanController`, the request contexts and `ErrorMiddleware` in `GatewayHTTP`.

## Naming

| Kind | Name | Example |
|---|---|---|
| Gateway | Target `GatewayHTTP`, and in microservices the executable `Gateway`; router builder `<Project>API`; `<Resource>Controller` per resource; `IdentityRequestContext`, `AdministratorRequestContext` | `BookshelfAPI`, `LoanController` |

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
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [gateway.md](references/gateway.md) | A route or its breaking change, a request context, controller or error mapping |
| [transport.md](references/transport.md) | The gateway's upstream clients, the edge in front of it, CORS |
| [monolith.md](references/monolith.md) | The HTTP API of a modular monolith, over in-process gRPC or direct calls |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **architecture** skill's Add a service and Add an operation run Add a route, as does a route added on its own. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Add the gateway](references/checklists.md#add-the-gateway) | The public HTTP API |
| [Add a route](references/checklists.md#add-a-route) | A route and its OpenAPI operation, or a change to one |
