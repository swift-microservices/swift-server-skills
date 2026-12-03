# Valkey

Valkey holds short-lived values with an expiry: one-time codes, challenges, rate counters, caches. It is never part of a database transaction, and never holds data that must survive a restart of the store. A system's events on the Valkey driver are the **events** skill's.

Identity keeps password reset codes there:

```swift
package import IdentityCore
package import Valkey

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// A user's reset code, as its digest, from the moment it's sent until it's redeemed or expires.
package struct ValkeyResetCodeRepository<Client: ValkeyClientProtocol>: ResetCodeRepository {
    private let client: Client

    package init(client: Client) {
        self.client = client
    }

    /// `SET` with an expiry under `identity:reset-code:<user id>`, replacing the user's last code.
    package func store(_ resetCode: ResetCode, lifetime: Duration) async throws {
        …
    }

    /// `DELIFEQ`, so the code is redeemed once even when two requests race, and a wrong one stays stored.
    package func redeem(userID: UUID, digest: String) async throws -> Bool {
        …
    }
}
```

- The repository is generic over `ValkeyClientProtocol`, takes the client in its initializer, and lives in XValkey; the use case holds it as a port.
- A reset code is keyed by its user, so the user's failures are counted before the code is checked (the **authentication** skill's attempt limits), and stored as its digest (the **authentication** skill's secrets Identity issues).
- Keys are as [naming](../SKILL.md#naming) gives them, so services sharing an instance never collide, and each service's ACL user reaches only its own ([transport](transport.md#valkey)).
- Every write sets its expiry, passed by the use case from its policy, never configured in the store.
- A cache is never the source of truth and never holds a decision. Its expiry is the use case's staleness budget, and its read answers `nil` on a miss and on a Valkey error, which the repository logs as a warning, so the use case reads the database and carries on.
- A use case that changes a cached value's source deletes its key after the transaction commits, never before, so no read refills it from the old row; a delete that fails is logged as a warning, and the expiry bounds how long the value stays stale.
- A value for one user is keyed by that user too, since Valkey has no row-level security.
- The executable builds one `ValkeyClient` over TLS, as its user ([transport](transport.md#valkey)).
