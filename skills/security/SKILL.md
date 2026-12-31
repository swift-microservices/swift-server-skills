---
name: security
description: Secures a Swift server's connections and secrets. Use when setting up TLS or mutual TLS to Temporal, Postgres or Valkey, certificates and their reloading, signing keys mounted as files, passwords and API keys, which process holds which secret, or reviewing what each connection proves. Builds on swift-nio-ssl and swift-nio-extras' certificate reloader. Not for users' sign-in or tokens. Applies even when the user only says TLS, certificates or secrets.
---

# Security

Every connection that leaves the process is encrypted and proves who is at each end, and each process holds only the secrets it uses.

## Instructions

- Copy the [checklist](#checklists) into the response, tick each item as it's done, and end with it.
- Load the **configuration** skill when a setting is new, and the **executable** skill when a root changes.
- After the conversation is compacted, load this skill again.

## Connections

| Connection | Transport | Proves |
|---|---|---|
| A client to the edge | TLS, which ends at the edge | The edge to the client; the user by the token they present |
| The edge to `serve` | HTTP on a private network | Nothing: `serve` listens nowhere else |
| `serve` and the worker to Temporal | Mutual TLS, or what the hosted service asks for | Both ends, and the process to its namespace |
| Each process to Postgres | TLS that verifies the server, unless the network between them is private | The process, as one database role |
| `serve` to Valkey | TLS, with the backend's own user | The server, and the process by its password |
| A process to a provider | HTTPS | The process by its API key |

Modules call each other inside the process. What keeps them apart is the package's targets and, in the database, each table's row-level security.

## Secrets

- A password or an API key is a setting, read with `isSecret: true`. A signing key or a certificate is a file the deployment mounts read-only, whose path is the setting.
- `serve` alone reads the key that signs tokens. `migrate` alone reads the owner's password. The worker reads the providers' keys it sends with.
- A secret leaves the process only to prove itself: logs, errors and traces carry none, and a workflow payload holds only a short-lived code or link token the run itself emails.
- What the backend issues, such as a refresh token, is stored as its digest (the **authentication** skill).

## Examples

A certificate pair is read again from disk as the deployment renews it, so a renewal needs no restart. The reader is the executable's, for every pair:

```swift
extension TimedCertificateReloader.Configuration {
    /// ## Configuration keys
    /// - `certificatePath`, `privateKeyPath` (string, required): the PEM pair.
    /// - `refreshIntervalSeconds` (int, required): how often the files are read.
    init(config: ConfigReader) throws { … }
}

extension HTTP2ClientTransport.Posix.TransportSecurity {
    /// ## Configuration keys
    /// - `trustRootsPath` (string, required): the PEM bundle of the authority that signs the server.
    static func mTLS(
        config: ConfigReader,
        certificateReloader: any CertificateReloader
    ) throws -> HTTP2ClientTransport.Posix.TransportSecurity {
        let trustRootsPath = try config.requiredString(forKey: "trustRootsPath")
        return try .mTLS(certificateReloader: certificateReloader) { tls in
            tls.trustRoots = .certificates([.file(path: trustRootsPath, format: .pem)])
            tls.serverCertificateVerification = .fullVerification
        }
    }
}
```

- `makeReloaderValidatingSources(configuration:)` fails the start on a missing or mismatched pair. A pair that can't be read later keeps the last good one, and `onCertificateLoadFailed` logs a warning.
- The reloader starts in the `ServiceGroup` before the client that presents its pair.
- Postgres's TLS is set by `PostgresClient.Configuration`'s reader (the **configuration** skill): `tls.mode` is `require` in the defaults, and `tls.trustRootsPath` names a private authority's roots.

## Checklists

### Secure a connection

```
- [ ] What each end proves, from Connections
- [ ] Its settings: the host, the trust roots, the pair or the secret, for this process alone (Secrets)
- [ ] A certificate pair: its reloader, in the ServiceGroup before its client (Examples)
- [ ] The delivery skill's Verify
```

## Gotchas

- A reloader left out of the `ServiceGroup` never reloads, so connections fail once the pair it read at startup expires.
- `tls.mode` set to `disable` connects to Postgres in the clear without an error: it's for a database on the same private network.
