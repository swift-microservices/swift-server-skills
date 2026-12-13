# Access tokens

The token's payload and types are `<Project>JWT`'s, linked by `IdentityJWT`, which issues, and the executable, which builds the verifier.

## Contents
- The payload
- Issuing
- Verifying
- The keys
- Organizations

## The payload

```swift
/// An access token's payload: who the user is, in what role, issued by whom, and until when.
package struct JWTUserIdentity: JWTPayload, Equatable {
    package let subject: UserIDClaim
    package let role: UserRoleClaim
    package let issuer: IssuerClaim
    package let issuedAt: IssuedAtClaim
    package let expiration: ExpirationClaim

    private enum CodingKeys: String, CodingKey {
        case subject = "sub"
        case role
        case issuer = "iss"
        case issuedAt = "iat"
        case expiration = "exp"
    }

    package func verify(using algorithm: some JWTAlgorithm) throws {
        try expiration.verifyNotExpired()
    }
}
```

- It carries identity alone. A use case reads anything else, such as what a user bought, from the module that owns it.
- `UserIDClaim` holds a `UUID` and writes it lowercase, so a subject that isn't one fails to decode.
- `UserIdentity`, in `<Project>Core`, is what the rest of the backend sees: `userId` and `role`.

## Issuing

Identity's use cases sign through a port, `AccessTokenIssuer`, which `IdentityJWT` implements over `JWTIssuer<JWTUserIdentity>`:

```swift
let identity = UserIdentity(userId: user.id, role: user.role)
let accessToken = try await accessTokenIssuer.issue(for: identity, lifetime: sessionPolicy.accessTokenLifetime)
```

Each refresh reads the user again, so a token names the role they have today.

## Verifying

`UserIdentityAuthenticator`, an `Authenticator<String, UserIdentity>` over `JWTAuthenticator<JWTUserIdentity>`, verifies a token and answers the user. `Gateway` holds it as the protocol.

## The keys

- The pair is Ed25519, one per environment: `jwt.privateKeyPath` and `jwt.publicKeyPath` name its PEM files, which `JWTIssuer(config:)` and `JWTAuthenticator(config:)` read at startup.
- Another kind of token, such as a licence an app verifies offline, has a pair of its own.
- Replacing the pair ends every access token at once, and clients refresh, since a refresh token isn't signed with it.

## Organizations

Where people act for an organization, the token names the one its session acts for in an optional `org` claim, `UserIdentity.organizationId`. `Identity` checks the membership before it signs, and switching organization is a refresh that names another. The database's side is the **persistence** skill's organizations.
