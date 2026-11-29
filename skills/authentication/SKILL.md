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
| [tokens.md](references/tokens.md) | The token's payload, issuing or verifying it, the caller in `OperationContext`, the key files, a rotation, the JWK Set |
| [sessions.md](references/sessions.md) | The session policy, refresh tokens, sign-out, the routes without a caller |
| [credentials.md](references/credentials.md) | Passwords, the secrets Identity issues, reset codes, attempt limits, answers that reveal nothing |

## Instructions

Copy the task's checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. The `.md` files a checklist names are in `references/`.

### Add Identity

A new backend's token issuer, before the services that verify its tokens.

```
- [ ] Ask the user: will APIs outside this system verify these access tokens? Record the answer in the plan's Decisions
- [ ] Identity: accounts, credentials, sessions, organizations and who belongs to each (the architecture skill's Add a service)
- [ ] <project>-core: UserIdentity, UserRole, OperationContext.user and JWT+EdDSA.swift (tokens.md)
- [ ] Key files: Identity's jwt.privateKeyPath, every verifier's jwt.publicKeyPath (tokens.md#signing-keys)
- [ ] SessionPolicy and PasswordPolicy with their starting values, from configuration (sessions.md#the-session-policy)
- [ ] Only if other APIs verify the tokens: GET /.well-known/jwks.json on the gateway (tokens.md#the-jwk-set)
- [ ] The delivery skill's Verify
```

### Add sign-in

Sign-in, and each of refresh, sign-out and password reset.

```
- [ ] Search online for its standard, then an implementation to adopt; invent nothing (the architecture skill's building the established way)
- [ ] Sign-in: the account found by its address, its attempt limit checked before the password (credentials.md#attempt-limits), the password checked (credentials.md#passwords), a session and its tokens issued (tokens.md#one-issuer)
- [ ] Refresh: the presented token rotated in one transaction, a reused one ending its session (sessions.md#refresh-tokens)
- [ ] Sign-out: the one session the refresh token belongs to ends (sessions.md#refresh-tokens)
- [ ] Password reset: a code kept as its digest in Valkey, redeemed under its attempt limit, the same answer for an unknown address (credentials.md#reset-codes, credentials.md#answers-that-reveal-nothing)
- [ ] Routes in the no-caller tier (sessions.md#routes-without-a-caller); every case's status (the grpc skill's status codes)
- [ ] Tests (the testing skill)
- [ ] The delivery skill's Verify
```

### Protect a route or an RPC

A route or RPC that needs a caller, a role or a tenant.

```
- [ ] The route's tier (the hummingbird skill's request contexts and tiers)
- [ ] The handler's requireUser() before converting the request (Authorization in layers, above)
- [ ] The use case's rule: the role, the resource's ownership and state (the architecture skill's authorization)
- [ ] Row-level security under the tenant's rows (the persistence skill's row-level security)
- [ ] Another user's resource answers as a missing one does
- [ ] The delivery skill's Verify
```

### Rotate a signing key

Replacing an environment's key pair.

```
- [ ] Add the new public key to every verifier's file, and deploy every verifier (tokens.md#rotating-a-key)
- [ ] Point Identity's jwt.privateKeyPath at the new private key, and deploy Identity
- [ ] After one access-token lifetime, remove the old public key from every file, and deploy again
- [ ] The JWK Set, if served, lists both keys until then (tokens.md#the-jwk-set)
```

### Review authentication

Reviewing a backend's authentication.

```
- [ ] One issuer; the gateway and each service verify every token (tokens.md)
- [ ] The token carries identity only (tokens.md#the-payload)
- [ ] Refresh tokens rotate, and a reused one ends its session (sessions.md#refresh-tokens)
- [ ] Passwords hashed off the cooperative pool, over 72 bytes refused (credentials.md#passwords)
- [ ] Attempt limits before the secret is checked; a failed count fails the request (credentials.md#attempt-limits)
- [ ] Anonymous answers reveal nothing (credentials.md#answers-that-reveal-nothing)
- [ ] The JWK Set served only if the plan says other APIs verify the tokens (tokens.md#the-jwk-set)
- [ ] Findings, each with a file and line or an empty grep, the rule and the fix; change code only when asked
- [ ] The delivery skill's Verify's build and tests; report each result
```
