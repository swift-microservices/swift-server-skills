# Valkey

Valkey holds values a restart may lose, each with an expiry: a cache of what Postgres keeps, and counters. What must survive, such as a session or a token's digest, is a Postgres row. A module with such a value has the target `XValkey`, whose types implement ports of `X`:

```swift
/// Counts an account's failed sign-ins, for as long as its window lasts.
package struct ValkeySignInFailureCounter<Client: ValkeyClientProtocol>: SignInFailureCounter {
    private let client: Client

    package init(client: Client) { … }

    package func failures(userId: UUID) async throws -> Int { … }

    /// Counts one more, and starts the window with the first.
    package func recordFailure(userId: UUID, window: Duration) async throws { … }
}
```

- A port like any other: the use case calls it outside its transaction.
- A key is `<module>:<purpose>:<id>`, such as `identity:sign-in-failures:<user id>`, and every write sets an expiry, which the module's policy gives.
- A value about one user is keyed by that user, since nothing like row-level security stands behind it.
- A cache that fails reads as a miss, and logs a warning. A change to what it copies deletes the key after the commit.
- `serve` builds one `ValkeyClient`, over TLS and as the backend's own Valkey user, and runs it in the `ServiceGroup` (the **executable** skill).
