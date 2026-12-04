---
name: authentication
description: Authenticates users of Swift server backends. Use when adding sign-up, sign-in, sessions, refresh tokens, password reset or password hashing, attempt limits, JWT access tokens and their signing keys, a JWK Set for other APIs, an authenticated or administrators' route or RPC, roles or organizations in a token, or reviewing a Swift server's authentication. Builds on swift-authentication and its JWT, gRPC and Hummingbird packages, with one token issuer. Not for an app's sign-in screens. Applies even when the user only says login or auth.
---

# Authentication

## Purpose

Decides how users are known and admitted to a Swift backend: the one token issuer, the access token's payload, verifying it and binding the caller, the signing keys and their rotation, the JWK Set when other APIs verify the tokens, sessions and refresh tokens, passwords, reset codes, attempt limits, answers that reveal nothing, and authorization in layers. How processes prove themselves to each other, and how each connection is secured, are the **security** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Identity, the one token issuer, with `jwt.privateKeyPath` and `JWTIssuer(privateKey:)`; every verifier's `jwt.publicKeyPath` and `JWTAuthenticator(publicKeys:)`; `UserIdentity` and `UserRole` in `bookshelf-core`; `BcryptPasswordHasher`; reset codes in Valkey; a branch's librarians for a role held at an organization.

## Authorization in layers

Each layer refuses what it can see; the use case decides.

| Layer | Checks |
|---|---|
| The gateway's tier | A valid token where the route needs a caller; the role where it needs an administrator, and no other role |
| The handler | `requireUser()` where the RPC acts for a caller, before converting the request |
| The use case | The rule: the role, the resource's ownership and state (the **architecture** skill's authorization) |
| Row-level security | The tenant: a caller's transaction sees only the caller's rows (the **persistence** skill's row-level security) |

- Every layer but the use case is defense in depth. A rule that exists only in the gateway or only in a policy is missing from the domain.
- A caller asking for another user's resource gets the answer a missing resource gets.

## Troubleshooting

- A token whose `kid` a verifier's key file lacks fails there as `unauthenticated`, so a new key reaches every verifier before Identity signs with it ([rotating a key](references/tokens.md#rotating-a-key)).
- A failed read of the attempt count fails the request; letting it through would turn the limit off for as long as Valkey is down ([attempt limits](references/credentials.md#attempt-limits)).
- A password over 72 bytes would sign in with its first 72 alone, so Identity refuses it ([passwords](references/credentials.md#passwords)).

## Prerequisites

- swift-authentication, swift-authentication-jwt, swift-authentication-grpc and swift-authentication-hummingbird, at the versions the **architecture** skill's stack gives.
- The **architecture** skill, whose shapes this skill builds on; **executable**, whose roots build the issuer and the verifiers; **delivery**, whose Verify ends every change; **persistence**, for Identity's tables and Valkey; **hummingbird**, for the tiers; **grpc**, for the interceptors and status codes; and **code-style**, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- An app's sign-in screens, and its SDK's token refresh, are outside this skill.
- Erasing a person's data across services is a workflow about data, not covered here.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [tokens.md](references/tokens.md) | The token's payload, issuing or verifying it, the caller in `OperationContext`, the key files, a rotation, the JWK Set |
| [sessions.md](references/sessions.md) | The session policy, refresh tokens, sign-out, the routes without a caller |
| [credentials.md](references/credentials.md) | Passwords, the secrets Identity issues, reset codes, attempt limits, answers that reveal nothing |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Add Identity](references/checklists.md#add-identity) | A new backend's token issuer, before the services that verify its tokens |
| [Add sign-in](references/checklists.md#add-sign-in) | Sign-in, and each of refresh, sign-out and password reset |
| [Protect a route or an RPC](references/checklists.md#protect-a-route-or-an-rpc) | A route or RPC that needs a caller, a role or a tenant |
| [Rotate a signing key](references/checklists.md#rotate-a-signing-key) | Replacing an environment's key pair |
| [Review authentication](references/checklists.md#review-authentication) | Reviewing a backend's authentication |
