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

Identity's use cases sign through a port, `AccessTokenIssuer`:

```swift
let identity = UserIdentity(userId: user.id, role: user.role)
let accessToken = try await accessTokenIssuer.issue(for: identity, lifetime: sessionPolicy.accessTokenLifetime)
```

Each refresh reads the user again, so a token names the role they have today.

`IdentityJWT`'s `JWTAccessTokenIssuer` implements the port over a `JWTKeyCollection`, the `kid` of the key it signs with, and the issuer's name:

```swift
package func issue(for identity: UserIdentity, lifetime: Duration) async throws -> AccessToken {
    let issueDate = Date.now
    let expirationDate = issueDate.addingTimeInterval(lifetime / .seconds(1))
    let payload = JWTUserIdentity(
        subject: UserIDClaim(value: identity.userId),
        role: UserRoleClaim(value: identity.role),
        issuer: IssuerClaim(value: issuerName),
        issuedAt: IssuedAtClaim(value: issueDate),
        expiration: ExpirationClaim(value: expirationDate)
    )
    let value = try await keys.sign(payload, kid: kid)
    return AccessToken(value: value, expirationDate: expirationDate)
}
```

## Verifying

`<Project>Core` holds the protocol `Gateway` authenticates through, and `<Project>JWT`'s `UserIdentityAuthenticator` implements it over the keys that verify a token:

```swift
package protocol Authenticator: Sendable {
    func authenticate(_ token: String) async throws -> UserIdentity
}

package struct UserIdentityAuthenticator: Authenticator {
    private let keys: JWTKeyCollection

    …

    package func authenticate(_ token: String) async throws -> UserIdentity {
        let payload = try await keys.verify(token, as: JWTUserIdentity.self, iteratingKeys: true)
        return UserIdentity(payload)
    }
}
```

A token is checked against the key its `kid` names, or the collection's default when it names none, and then against every other key.

## The keys

- The pair is Ed25519, one per environment: `jwt.privateKeyPath` and `jwt.publicKeyPath` name its PEM files. The executable's readers load each into a `JWTKeyCollection` at startup:

  ```swift
  extension UserIdentityAuthenticator {
      /// The key that verifies access tokens: the public half of the Ed25519 key that signs them.
      ///
      /// ## Configuration keys
      /// - `publicKeyPath` (string, required): the PEM file holding the public key.
      /// - `kid` (string, optional): the key's identifier, as `JWTAccessTokenIssuer` names it in each token's header.
      init(config: ConfigReader) async throws {
          let publicKeyPath = try config.requiredString(forKey: "publicKeyPath")
          let kid = config.string(forKey: "kid").map { JWKIdentifier(string: $0) }
          let publicKey = try EdDSA.PublicKey(pem: String(contentsOfFile: publicKeyPath, encoding: .utf8))
          let keys = JWTKeyCollection()
          await keys.add(eddsa: publicKey, kid: kid)
          self.init(keys: keys)
      }
  }
  ```

  `JWTAccessTokenIssuer(config:)` reads `privateKeyPath` and `kid` the same way, and `issuer`, the value of each token's `iss` claim.
- A collection keeps one key without a `kid`, so each further key is added under its own.
- Another kind of token, such as a licence an app verifies offline, has a pair of its own.
- Replacing the pair ends every access token at once, and clients refresh, since a refresh token isn't signed with it.

## Organizations

Where people act for an organization, the token names the one its session acts for in an optional `org` claim, `UserIdentity.organizationId`. `Identity` checks the membership before it signs, and switching organization is a refresh that names another. The database's side is the **persistence** skill's organizations.
