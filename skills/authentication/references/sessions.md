# Sessions

How a user stays signed in: the session policy and its starting values, refresh tokens and their rotation, sign-out, and the routes that take no caller.

## Contents
- The session policy
- Refresh tokens
- Routes without a caller

## The session policy

Identity holds its session and password rules in policy types, read from configuration with these starting values, which the plan records and may change (the **architecture** skill's configuration):

```swift
/// How long Identity's tokens live, and how many failed sign-ins it allows.
package struct SessionPolicy: Sendable {
    /// How long an access token lives: a revoked session or a changed role reaches every service within it.
    package let accessTokenLifetime: Duration
    /// The failed sign-ins an account may have within the window before Identity refuses the next.
    package let maximumSignInFailures: Int
    package let signInFailureWindow: Duration
    /// The same for redeeming a reset code.
    package let maximumResetCodeFailures: Int
    package let resetCodeFailureWindow: Duration
}
```

| Value | Starting value |
|---|---|
| `accessTokenLifetime` | 15 minutes |
| `maximumSignInFailures` in `signInFailureWindow` | 5 in 15 minutes |
| `maximumResetCodeFailures` in `resetCodeFailureWindow` | 5 in 15 minutes |
| `PasswordPolicy.bcryptCost` | 12 ([passwords](credentials.md#passwords)) |

- A use case takes the policy it applies, so its tests set any value.
- A shorter access token reaches a revoked session sooner and costs a refresh more often; the plan records why a value moved.

## Refresh tokens

- A refresh token is an opaque random secret Identity stores only as its digest ([secrets Identity issues](credentials.md#secrets-identity-issues)), and accepts only on its refresh and sign-out RPCs.
- Each refresh replaces the refresh token: in one transaction, the use case moves the presented token from active to used with a conditional write, and stores its successor in the same session. A used token presented again was copied, by whoever holds either copy, so the use case ends the whole session and refuses; the holder of the real one signs in again.
- Sign-out ends the one session that refresh token belongs to.
- Acting for another organization takes a new access token from Identity, proved by the refresh token; the new token names the organization in `org` (the **persistence** skill's organization tenants).

## Routes without a caller

Sign-in, refresh, sign-out and a change of organization take no access token, so the gateway routes them in its no-caller tier (the **hummingbird** skill's request contexts and tiers), and Identity's RPCs for them sit in `XService`'s anyone group (the **grpc** skill's a service's gRPC services).
