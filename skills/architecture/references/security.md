# Security

Who proves what on each hop, mutual TLS with certificate reloading, Postgres logins, secrets and webhooks. How users are known and admitted is the **authentication** skill's.

## Contents
- The trust model
- Mutual TLS
- Postgres
- Secrets
- Webhooks

## The trust model

| Hop | Transport | Proves |
|---|---|---|
| Client to the edge | TLS | The edge to the client |
| Edge to the gateway | TLS between proxies, as the deployment chooses; plain HTTP on the gateway's private interface | Nothing more: the gateway trusts its private network for this hop only |
| Gateway to a service's `XService` | gRPC over mTLS, with the caller's token | Both processes by certificate; the user by the token, verified again by the service |
| A service or worker to another's `XInternalService` | gRPC over mTLS | Both processes by certificate; the request names the user it acts for |
| A process to Temporal | As the plan's answer sets (the **temporal** skill's worker) | The process, admitted to its service's namespace only |
| A process to Postgres | As the plan's answers set ([Postgres](#postgres)) | The process, as one of its service's roles |
| A process to Valkey | TLS, required, against the environment's authority, as its service's ACL user (`authentication.*`) | The server by certificate; the process by its password, admitted to its service's keys only |
| A worker to Kafka | TLS, required, against the environment's authority, as its service's Kafka user, by SCRAM-SHA-512 (`kafka.authentication.*`) | The server by certificate; the process by its password, admitted to write its service's topics and read the ones the plan lists for it |
| Inside the database | Row-level security | The tenant, by the setting bound to the transaction |

- Each service has its own Valkey ACL user, named for it, whose key pattern is the service's prefix (`~identity:*`), so a service whose password leaks exposes no other service's keys. The deployment creates the users; the service names them in its defaults.
- Each service with events (the **events** skill) has its own Kafka user, named for it, whose ACLs write only its own topics and read only the topics, in its own group, that the plan lists for it. A password proves it rather than the process's certificate: swift-kafka-client loads a certificate once, so a renewed one would reach it only on a restart.
- The edge proxy and certificate issuance belong to the deployment; this skill fixes what each process presents and checks.

## Mutual TLS

Every gRPC connection is mutual TLS against a private certificate authority per environment. Valkey and Kafka connections are TLS against that authority, with a password proving the process. Temporal and Postgres connect as the plan's answers set (the **temporal** skill's worker, and [Postgres](#postgres)). Each process has a certificate and key, mounted read-only at configured paths, whose DNS names cover the hosts its clients dial and include its identity (`loans`, `loans-worker`).

`<Project>Transport` holds the readers every executable uses:

```swift
public import Configuration
public import GRPCNIOTransportHTTP2
public import NIOCertificateReloading

extension HTTP2ServerTransport.Posix.TransportSecurity {
    /// Requires every peer to present a certificate the trust roots signed.
    ///
    /// ## Configuration keys
    /// - `trustRootsPath` (string, required): the PEM bundle of the authority that signs peers.
    public static func mTLS(config: ConfigReader, certificateReloader: any CertificateReloader) throws -> Self {
        let trustRootsPath = try config.requiredString(forKey: "trustRootsPath")
        return try .mTLS(certificateReloader: certificateReloader) {
            $0.trustRoots = .certificates([.file(path: trustRootsPath, format: .pem)])
            $0.clientCertificateVerification = .noHostnameVerification
        }
    }
}

extension TimedCertificateReloader.Configuration {
    /// The process's certificate and key, reloaded from disk as the deployment renews them.
    ///
    /// ## Configuration keys
    /// - `certificatePath`, `privateKeyPath` (string, required): the PEM pair.
    /// - `refreshIntervalSeconds` (int, default 60): how often the files are read.
    public init(config: ConfigReader) throws {
        …  // the PEM sources and the interval
    }
}
```

- The server requires a client certificate signed by the trust roots and doesn't match it against a hostname; the client verifies the server's chain and hostname in full. The client's reader, on `HTTP2ClientTransport.Posix.TransportSecurity`, differs in one line: `$0.serverCertificateVerification = .fullVerification`.
- `TimedCertificateReloader` from swift-nio-extras is the `CertificateReloader` that `.mTLS(certificateReloader:)` takes. The root sets the configuration's `logger` and its `onCertificateLoadFailed`, which logs a warning ([configuration](composition.md#configuration)). `makeReloaderValidatingSources(configuration:)` loads the pair before any transport is built, so missing, malformed or mismatched files fail startup.
- The reloader runs in the `ServiceGroup` as it is ([lifecycle](composition.md#lifecycle)), re-reading the files every interval. New handshakes use the new pair, and servers bound connection age so every connection handshakes again (the **grpc** skill's transports); a failed reload keeps the last good pair and logs a warning.
- One reloader per certificate pair: the process's pair under `tls` for gRPC, and any pair the plan's answers give Temporal or Postgres under that connection's scope (`temporal.tls`).
- Issuing and renewing certificates is the deployment's job; the process only reads files. A new trust root joins every trust bundle beside the old one, with a restart of each process, before any pair it signs is mounted, and the old root leaves once no mounted pair chains to it.
- A local run uses the same mTLS, with a development authority and pairs whose DNS names hold the production identities (`loans`, `loans-worker`). No process has a plaintext or no-verification mode, so nothing that only works locally ships.
- Internal RPCs take business input and enforce the resource's rules, never trusting the caller to have checked.

An internal RPC admits only the processes the plan lists as its callers. `<Project>Transport`'s `InternalCallerInterceptor` holds each listed RPC's callers and is the first interceptor on every service of every server (the **grpc** skill's interceptors):

```swift
public import GRPCCore
import GRPCNIOTransportHTTP2
public import Logging
import X509

/// Admits to each listed RPC only the processes whose certificates name one of its callers.
public struct InternalCallerInterceptor: ServerInterceptor {
    private let callers: [MethodDescriptor: Set<String>]
    private let logger: Logger

    public init(callers: [MethodDescriptor: Set<String>], logger: Logger) {
        …
    }

    public func intercept<Input: Sendable, Output: Sendable>(
        request: StreamingServerRequest<Input>,
        context: ServerContext,
        next:
            @concurrent @Sendable (
                _ request: StreamingServerRequest<Input>,
                _ context: ServerContext
            ) async throws -> StreamingServerResponse<Output>
    ) async throws -> StreamingServerResponse<Output> {
        …  // the DNS names of `HTTP2ServerTransport.Posix.Context`'s `peerCertificate`, or `permissionDenied`
    }
}
```

- A listed RPC admits a peer whose certificate's DNS subject alternative names include one of its callers, compared case-insensitively, and refuses any other, or a call with no certificate, with `permissionDenied`. The common name is never read. An RPC the map doesn't list passes.
- The executable's reader in `Configuration/` builds the map from the internal contract's descriptors, a string array per RPC under `grpc.server.internalCallers`, named for the RPC (`grpc.server.internalCallers.getBook`), whose defaults are the plan's callers: Catalog's `GetBook` lists `loans` and `loans-worker` ([the plan](system.md#the-plan)).
- The gateway is never a caller: it faces the internet, and an internal RPC takes the user it acts for in its input, past tokens and row-level security.

## Postgres

How each role logs in, the TLS mode, and the rest of a service's Postgres setup are questions the plan puts to the user, with no default and no recommendation ([the plan](system.md#the-plan)). The skill assumes none of them:

- `<Project>Persistence`'s reader, `PostgresClient.Configuration(config:role:)`, takes what the answer needs, such as a certificate reloader or a password's file, and every role's client is built through it (the **persistence** skill's connections and timeouts).
- Only `migrate` and `build-indexes` log in as the owner, so no process that serves requests or runs activities holds the owner's credentials.
- The deployment provides the server's side of the answer; the service names the database and its roles ([naming](conventions.md#naming)).
- On an instance several services share ([data placement](system.md#data-placement)), a role migration revokes `CONNECT` on the service's database from `PUBLIC` and grants it to the service's own roles: Postgres lets every role connect to a new database, so another service's leaked login would otherwise reach it.

## Secrets

- A secret, such as a password, an API key, a webhook's signing secret or a private key, reaches the process as a file the deployment mounts, never in an image or a repository.
- An environment variable holds a secret only on a platform that can deliver it no other way, recorded under the plan's Decisions with the exposure it accepts: `docker inspect` and `/proc/<pid>/environ` show it to anyone who can read the container's configuration.
- Its configuration key is the file's path, named for the secret with `Path` (`jwt.privateKeyPath`, `resend.webhookSecretPath`, `valkey.authentication.passwordPath`), and the reader that needs the secret loads the file ([configuration](composition.md#configuration)). A secret from an environment variable takes the key without `Path` (`jwt.privateKey`), read as a secret. The value never reaches a log line.

## Webhooks

A provider's webhook arrives with no token: its signature over the body is its proof. Loans receives Resend's delivery events for its overdue notices this way.

- Its RPC is in `XService`'s anyone group (the **grpc** skill's contracts). The gateway forwards the body unparsed with the headers the provider signs with (the **hummingbird** skill's controllers), since the signature covers the exact bytes.
- The use case verifies before anything else, through a port its provider target implements (`NoticeEventVerifier`, `ResendNoticeEventVerifier`), with the signing secret loaded from its file ([secrets](#secrets)). A signature or timestamp the verifier refuses is the use case's `signatureRejected` (the **grpc** skill's status codes); checking the timestamp keeps a captured event from being replayed.
- It runs on the internal database: no caller is bound, so a tenant policy would hide every row (the **persistence** skill's database roles).
- Providers retry, so an event acts once: the transaction that acts also records the provider's event id under a unique key. A repeat that finds it changes nothing in the database, then starts the event's workflow, if it has one, as the first delivery did: the deterministic id joins a run that exists and starts one whose start was lost after the first commit.
- It answers once the event is recorded. Work that takes longer, or calls out, is a workflow the use case starts (the **temporal** skill's starting a run).
