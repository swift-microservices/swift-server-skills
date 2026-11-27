# Tokens

The access token every service verifies: who issues it, its payload, how each process verifies it and binds the caller, the signing keys and their rotation, and the JWK Set for APIs outside the system.

## Contents
- One issuer
- The payload
- Verifying and binding the caller
- Signing keys
- Rotating a key
- The JWK Set

## One issuer

One issuer signs every access token: Identity, with the Ed25519 private key in the file at `jwt.privateKeyPath`. Every process, Identity included, verifies with `JWTAuthenticator<UserIdentity>` against the public keys in the file at `jwt.publicKeyPath` ([signing keys](#signing-keys)).

- Identity's use cases issue access tokens through `any CredentialIssuer<UserIdentity, String>`, swift-authentication's protocol, which IdentityCore links as a library Core may link (the **architecture** skill's what Core may link); the executable passes the `JWTIssuer` it builds from the private key ([signing keys](#signing-keys)).
- No service asks Identity about a token it can verify: a revoked session or a changed role reaches every service once the token expires, within `SessionPolicy.accessTokenLifetime` ([sessions](sessions.md#the-session-policy)).

## The payload

The token's payload is `<project>-core`'s `UserIdentity`:

```swift
public struct UserIdentity: JWTPayload, Equatable, Sendable {
    public let userID: UUID
    public let role: UserRole
    public let organizationID: UUID?
    public let issuer: String
    public let issueDate: Date
    public let expirationDate: Date

    private enum CodingKeys: String, CodingKey {
        case userID = "sub"
        case role
        case organizationID = "org"
        case issuer = "iss"
        case issueDate = "iat"
        case expirationDate = "exp"
    }

    /// Writes `sub` and `org` lowercase, as every id on the wire is; `UUID`'s own encoding is uppercase.
    public func encode(to encoder: any Encoder) throws {
        …
    }

    public func verify(using algorithm: some JWTAlgorithm) throws {
        try ExpirationClaim(value: expirationDate).verifyNotExpired()
    }
}

/// A role as the token names it, open so a role added later decodes everywhere.
public struct UserRole: RawRepresentable, Hashable, Codable, ExpressibleByStringLiteral, Sendable {
    public static let user: UserRole = "user"
    public static let librarian: UserRole = "librarian"
    public static let admin: UserRole = "admin"

    public let rawValue: String

    public init(rawValue: String) { … }

    public init(stringLiteral value: String) { … }
}
```

- The token carries identity only: `sub`, `role`, `iss`, `iat`, `exp`, `aud` where an audience is used, and `org` where callers act for an organization (the **persistence** skill's organization tenants). It carries no permissions, entitlements, business state or personal data; a use case reads those from the service that owns them.
- The subject is the user's id and nothing else: a token whose `sub` isn't a UUID fails to decode, so no handler sees an identity without a user. `verify(using:)` checks every claim the system relies on: the expiry, and the issuer and audience where more than one exists.

## Verifying and binding the caller

- Each service's `BearerAuthenticationInterceptor` verifies again the token the gateway verified to pick a tier and forwards (the **hummingbird** skill's upstream clients). A token never travels on an internal RPC, into a workflow's input, or into a log.

`<Project>Authentication` spells the lookup of the bound principal once, for handlers, interceptors and logging:

```swift
extension OperationContext {
    /// The user behind the current request: the verified identity and the token that proved it.
    public var user: Principal<UserIdentity, String>? {
        get { self[PrincipalKey<UserIdentity, String>.self] }
        set { self[PrincipalKey<UserIdentity, String>.self] = newValue }
    }
}

extension Logger.MetadataProvider {
    /// The bound user's id on every log line of a request; nothing when no user is bound.
    public static let user = Logger.MetadataProvider {
        guard let user = OperationContext.current.user else {
            return [:]
        }

        return ["userID": "\(user.identity.userID)"]
    }
}
```

## Signing keys

The keys are static files, a key pair per environment, which the deployment mounts like a certificate: only Identity's serve process mounts the private key, and every process that verifies tokens mounts the public key file. `<Project>Authentication` builds both sides from them, in `JWT+EdDSA.swift`:

```swift
public import AuthenticationJWT
public import JWTKit

extension JWTIssuer {
    /// Signs with an Ed25519 private key, naming its `kid` in each token's header.
    public init(privateKey: EdDSA.PrivateKey) async {
        …
    }
}

extension JWTAuthenticator {
    /// Verifies against Ed25519 public keys, each found by the `kid` a token names.
    public init(publicKeys: [EdDSA.PublicKey]) async {
        …
    }
}
```

- A key's `kid` is its RFC 7638 thumbprint, so the issuer and every verifier derive it from the key itself. A token that names no `kid`, or one no verifier's file holds, fails as `unauthenticated`.
- The file at `jwt.publicKeyPath` holds one PEM public key, or two during a rotation; `<Project>Transport`'s reader, `JWTAuthenticator(config:)`, loads every key in it. Identity's executable reads `jwt.privateKeyPath` in its own `Configuration/` (the **architecture** skill's secrets).
- A process reads its key files once, at startup: a changed key reaches it with its next deploy.

## Rotating a key

A key changes by this runbook, in this order, so no verifier meets a token it can't check:

1. Add the new public key to every verifier's file beside the old one, and deploy every process that verifies tokens.
2. Point Identity's `jwt.privateKeyPath` at the new private key, and deploy Identity: its tokens now name the new `kid`.
3. Once one access-token lifetime (`SessionPolicy.accessTokenLifetime`) has passed, remove the old public key from every file, and deploy again.

## The JWK Set

The gateway serves the public keys only when the plan's answer says APIs outside the system verify the tokens, at `GET /.well-known/jwks.json`, where RFC 8615 places well-known resources. A system whose own processes are the only verifiers serves none, since every verifier reads the key file.

- `SigningKeyController`, in the no-caller tier, holds the keys the gateway's own `jwt.publicKeyPath` file holds, and answers them as `JWKSetResponse`, an RFC 7517 JWK Set: per key, `kty` `OKP`, `crv` `Ed25519`, `alg` `EdDSA`, `use` `sig`, the `kid` and the key as `x`. It calls no service.
- `BookshelfAPI`'s `addWellKnownRoutes(to:)` registers it on the router's `.well-known` group beside `v1`, and `openapi.yaml` documents the path with a path-level `servers` entry at the origin, since it's outside `/v1` (the **hummingbird** skill's router).
- During a rotation the set holds both keys, as the file does, so an outside verifier that caches it still finds the new `kid`.
