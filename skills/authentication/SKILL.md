---
name: authentication
description: Authenticates users of Swift server backends. Use when adding sign-up, sign-in, sessions, refresh tokens, password reset or password hashing, attempt limits, JWT access tokens and their signing key, a signed-in or administrators' route, roles or organizations in a token, or reviewing a Swift server's authentication. Builds on jwt-kit and hummingbird-auth. Not for an app's sign-in screens. Applies even when the user only says login or auth.
---

# Authentication

`Users` owns who a person is, and `Identity` how they prove it: passwords, sessions and access tokens. `serve` signs every token and verifies it on each request.

## Instructions

- Copy the task's [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **code-style** skill before writing Swift, the **architecture** skill for a use case's shape, and each other skill a line names as that line starts.
- After the conversation is compacted, load this skill again.

## Who may do what, in layers

| Layer | Refuses |
|---|---|
| The route's context | A request with no valid token (`401`), or no administrator's role (`403`) |
| The use case | What the rule refuses: the role, checked first, and the resource's state |
| Row-level security | Every row but the signed-in user's |

- The use case holds the rule; the other two are defense behind and before it.
- A resource the caller may not read answers as a missing one does.

## From the token to the transaction

1. `BearerAuthenticationMiddleware` verifies the access token and gives the request its `UserIdentity`: a user id and a role.
2. The handler passes it to the use case as `subject`.
3. `UserIdentityMiddleware` binds it to the request's task, where the database reads it and binds the id and role to each transaction.

Nothing below the middleware sees that a token is a JWT.

`<Project>Core` holds the binding: `withUserIdentity` binds the user for an operation, and `UserIdentity.current` reads it anywhere below:

```swift
extension UserIdentity {
    /// The signed-in user the current task acts for, or `nil` when it acts for none.
    package static var current: UserIdentity? { bound }

    @TaskLocal static var bound: UserIdentity? = nil
}

package func withUserIdentity<Result>(
    _ identity: UserIdentity,
    _ operation: () async throws -> Result
) async throws -> Result {
    try await UserIdentity.$bound.withValue(identity) {
        try await operation()
    }
}
```

## Sessions

| | Access token | Refresh token |
|---|---|---|
| Is | A JWT, signed with Ed25519 | 32 random bytes |
| Lives | 15 minutes, and nothing revokes it sooner | As long as its session, 30 days from the last refresh |
| Kept | Nowhere | As its SHA-256 digest |

Both lifetimes are in `SessionPolicy`. A role that changed, or a session that ended, takes effect by the next refresh.

## Examples

A refresh, in one transaction: the read locks the token, marks it used, extends the session, and creates the successor. A used token presented again was copied, so its session ends:

```swift
// Returns rather than throws, so the delete commits.
guard refreshToken.consumptionDate == nil else {
    _ = try await scope.sessionRepository.delete(id: refreshToken.sessionId)
    Logger.current.warning("Session ended: a consumed refresh token was presented again")
    return nil
}
```

## Checklists

### Add sign-in

```
- [ ] Users: the account's table, and FindUserByID and FindUserByEmail for other modules
- [ ] Run the architecture skill's Add a module for Identity (credentials.md, tokens.md)
- [ ] Sign in, refresh and sign out, on the identity role (credentials.md#sessions)
- [ ] Registration, which writes Users and then Identity: a workflow in Workflows (credentials.md#registration)
- [ ] Password reset and password change (credentials.md#password-reset)
- [ ] The daily cleanup of expired sessions (the temporal skill's worker)
- [ ] The delivery skill's Verify
```

### Protect a route

```
- [ ] The route's context (the hummingbird skill's who may reach a route)
- [ ] The use case's subject and its check (the architecture skill's use cases)
- [ ] Row-level security under the rows it reads (the persistence skill)
- [ ] Tests: no token, another user's, and a user on an administrator's route (the testing skill)
- [ ] The delivery skill's Verify
```

### Review authentication

```
- [ ] serve alone reads the signing key, and the token carries identity only (tokens.md)
- [ ] Refresh tokens rotate, and a used one ends its session (credentials.md#sessions)
- [ ] Passwords hashed off the cooperative pool and outside transactions (credentials.md#passwords)
- [ ] Tokens and codes stored as digests or in their workflow, each with an expiry and an attempt limit (credentials.md)
- [ ] Anonymous answers reveal no account (credentials.md#answers-that-reveal-nothing)
- [ ] Each administrator's use case checks the role itself
- [ ] Findings, each with its file and line, the rule and the fix; change code only when asked
```

## Gotchas

- bcrypt reads 72 bytes, so a longer password would sign in with its first 72: `Password` refuses it.
- Throwing after ending a copied token's session rolls the delete back, and the thief keeps the session.
- Signing in runs before anyone is bound, so on the app role its queries find no row: it runs on the identity role.

## References

| Reference | Read when |
|---|---|
| [tokens.md](references/tokens.md) | The access token: its payload, issuing, verifying, its keys and an organization's claim |
| [credentials.md](references/credentials.md) | Passwords, sessions, registration, password reset, attempt limits, what an answer reveals |
