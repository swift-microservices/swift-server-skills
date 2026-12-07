# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it. In a modular monolith over in-process gRPC each module verifies the token as a service does; with direct calls `GatewayHTTP` verifies it once, and a controller passes its subject to the use case in place of a handler's `requireUser()` (the **hummingbird** skill's monolith).

## Add Identity

```
- [ ] Ask the user: will APIs outside this system verify these access tokens? Record the answer in the plan's Decisions
- [ ] Run the architecture skill's Add a service for Identity: accounts, credentials, sessions, organizations and who belongs to each
- [ ] <project>-core: UserIdentity, UserRole, OperationContext.user and JWT+EdDSA.swift (tokens.md)
- [ ] Key files: Identity's jwt.privateKeyPath, every verifier's jwt.publicKeyPath (tokens.md#signing-keys)
- [ ] SessionPolicy and PasswordPolicy with their starting values, from configuration (sessions.md#the-session-policy)
- [ ] Only if other APIs verify the tokens: GET /.well-known/jwks.json on the gateway (tokens.md#the-jwk-set)
- [ ] The delivery skill's Verify
```

## Add sign-in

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

## Protect a route or an RPC

```
- [ ] The route's tier (the hummingbird skill's request contexts and tiers)
- [ ] The handler's requireUser() before converting the request (Authorization in layers)
- [ ] The use case's rule: the role, the resource's ownership and state (the architecture skill's authorization)
- [ ] Row-level security under the tenant's rows (the persistence skill's row-level security)
- [ ] A resource the caller may not read answers as a missing one does
- [ ] The delivery skill's Verify
```

## Rotate a signing key

```
- [ ] tokens.md#rotating-a-key's three steps, in order, each deployed before the next
- [ ] The JWK Set, if served, lists both keys until the old one leaves (tokens.md#the-jwk-set)
```

## Review authentication

```
- [ ] One issuer; the gateway and each service verify every token (tokens.md)
- [ ] The token carries identity only (tokens.md#the-payload)
- [ ] Refresh tokens rotate, and a reused one ends its session (sessions.md#refresh-tokens)
- [ ] Passwords hashed off the cooperative pool, over 72 bytes refused (credentials.md#passwords)
- [ ] Attempt limits before the secret is checked; a failed count fails the request (credentials.md#attempt-limits)
- [ ] Anonymous answers reveal nothing (credentials.md#answers-that-reveal-nothing)
- [ ] The JWK Set served only if the plan says other APIs verify the tokens (tokens.md#the-jwk-set)
- [ ] Findings, each its own bullet with a file and line or an empty grep, the rule and the fix; change code only when asked
- [ ] The delivery skill's Verify's build and tests; report each result
```
