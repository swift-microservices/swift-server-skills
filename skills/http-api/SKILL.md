---
name: http-api
description: Builds a Swift server's public HTTP API. Use when adding or changing a route, an OpenAPI operation, a request context or tier, a controller, a provider's webhook route, problem-details errors or a breaking change to the API. Builds on Hummingbird and swift-openapi-generator, as the gateway in front of gRPC services. Not for iOS or macOS app networking. Applies even when the user only says endpoint or REST.
---

# HTTP API

## Purpose

Decides the shape of the public HTTP API: the gateway's package, its OpenAPI document and generated types, request contexts and tiers, the router, controllers, conversions, errors, versions, upstream clients and the edge. Which services sit behind it and what they own are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `BookshelfAPI`, `LoanController`, the request contexts and `ErrorMiddleware` in `bookshelf-gateway`, and `ResendWebhookController` for a provider's webhook.

## Troubleshooting

- A route whose bearer token isn't an access token, such as a refresh token, sits in the no-caller tier, since the bearer middleware refuses a token it can't verify ([request contexts and tiers](references/gateway.md#request-contexts-and-tiers)).

## Prerequisites

- The **architecture** skill, whose shapes, composition roots, stack and Verify this skill builds on, and the **code-style** skill, which every Swift file follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/swift_ci.sh` and `scripts/check_boundaries.sh` check what this skill's code must pass.

## Limitations

- Client SDKs and frontends are outside this skill, as the **architecture** skill's out of scope lists.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist |
| [gateway.md](references/gateway.md) | A route or its breaking change, a request context, controller, webhook route or error mapping |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response, with the **architecture** skill's Verify lines in place of its final item, and tick each item as it's done. A line naming a sibling skill loads it there. A route added with an operation follows the **architecture** skill's Add an operation.

| Checklist | When |
|---|---|
| [Add the gateway](references/checklists.md#add-the-gateway) | The public HTTP API |
