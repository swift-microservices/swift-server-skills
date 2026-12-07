# Valkey

Valkey holds short-lived values, each with an expiry, that the service can lose on a restart of the store: one-time codes, challenges, rate counters, caches. Its writes stand apart from the database's transactions. A system's events on the Valkey driver are the **events** skill's.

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
- A reset code is keyed by its user, so the user's failures are counted before the code is checked (the **authentication** skill's attempt limits), and stored as its digest (the **authentication** skill's secrets a service issues).
- Keys follow [naming](../SKILL.md#naming), under the service's prefix, which its ACL user's key pattern matches; the executable builds one `ValkeyClient` over TLS as that user ([transport](transport.md#valkey)).
- Every write sets its expiry, passed by the use case from its policy.
- A cache holds only a copy of data the database keeps, and its expiry is the use case's staleness budget.
- A use case that changes a cached value's source deletes its key after the transaction commits, so the next read refills it from the new row.
- A cache's read and its delete log a Valkey error as a warning and don't throw: the read answers `nil`, as on a miss, so the use case reads the database, and a failed delete leaves the value stale until its expiry.
- A value for one user is keyed by that user too, since Valkey has no row-level security.
