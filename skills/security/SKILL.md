---
name: security
description: Secures connections between Swift services. Use when setting up TLS or mTLS, a certificate authority, certificates and their reloading, which processes may call an internal RPC, secrets mounted as files, or reviewing what each hop proves. Builds on swift-nio-ssl and swift-nio-extras' certificate reloader, with a private authority per environment. Not for users' sign-in or tokens. Applies even when the user only says TLS, certificates or secrets.
---

# Security

## Purpose

Decides who proves what on each hop between a backend's processes, and how: the trust model, mutual TLS against a private certificate authority per environment, each process's certificate and its reloading, `<Project>Transport`'s TLS and mTLS readers, which processes may call an internal RPC, and secrets as mounted files. How each technology's client applies it is that skill's `transport.md`; how users are known and admitted is the **authentication** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: the identities `loans` and `loans-worker` in their certificates, Catalog's `GetBook`, whose callers are `loans` and `loans-worker`, and `BookshelfTransport`'s readers in `bookshelf-core`.

## The trust model

| Hop | Transport | Proves |
|---|---|---|
| Client to the edge | TLS | The edge to the client |
| Edge to the gateway | TLS between proxies, as the deployment chooses; plain HTTP on the gateway's private interface | Nothing more: the gateway trusts its private network for this hop only |
| Gateway to a service's `XService` | gRPC over mTLS, with the caller's token | Both processes by certificate; the user by the token, verified again by the service |
| A service or worker to another's `XInternalService` | gRPC over mTLS | Both processes by certificate; the request names the user it acts for |
| A process to Temporal | As the plan's answer sets (the **temporal** skill's connecting) | The process, admitted to its service's namespace only |
| A process to Postgres | As the plan's answers set (the **persistence** skill's Postgres logins) | The process, as one of its service's roles |
| A process to Valkey | TLS, required, against the environment's authority, as its service's ACL user (`authentication.*`; the **persistence** skill's transport) | The server by certificate; the process by its password, admitted to its service's keys only |
| A worker to Kafka | TLS, required, against the environment's authority, as its service's Kafka user, by SCRAM-SHA-512 (`kafka.authentication.*`; the **events** skill's transport) | The server by certificate; the process by its password, admitted to write its service's topics and read the ones the plan lists for it |
| Inside the database | Row-level security | The tenant, by the setting bound to the transaction |


## Mutual TLS

Every gRPC connection is mutual TLS against a private certificate authority per environment. Valkey and Kafka connections are TLS against that authority, with a password proving the process. Temporal and Postgres connect as the plan's answers set (the **temporal** and **persistence** skills' transport). Each process has a certificate and key, mounted read-only at configured paths, whose DNS names cover the hosts its clients dial and include its identity: `<x>` for the serve process and `<x>-worker` for the worker (`loans`, `loans-worker`).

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
- `TimedCertificateReloader` from swift-nio-extras is the `CertificateReloader` that `.mTLS(certificateReloader:)` takes. The root sets the configuration's `logger` and its `onCertificateLoadFailed`, which logs a warning (the **configuration** skill). `makeReloaderValidatingSources(configuration:)` loads the pair before any transport is built, so missing, malformed or mismatched files fail startup.
- The reloader runs in the `ServiceGroup` as it is (the **executable** skill's ServiceGroup), re-reading the files every interval. New handshakes use the new pair, and servers bound connection age so every connection handshakes again (the **grpc** skill's transports); a failed reload keeps the last good pair and logs a warning.
- One reloader per certificate pair: the process's pair under `tls` for gRPC, and any pair the plan's answers give Temporal or Postgres under that connection's scope (`temporal.tls`).
- A process only reads its pair's files. A new trust root joins every trust bundle beside the old one, with a restart of each process, before any pair it signs is mounted, and the old root leaves once no mounted pair chains to it.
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
- The executable's reader in `Configuration/` builds the map from the internal contract's descriptors, a string array per RPC under `grpc.server.internalCallers`, named for the RPC (`grpc.server.internalCallers.getBook`), whose defaults are the plan's callers: Catalog's `GetBook` lists `loans` and `loans-worker` (the **architecture** skill's plan).
- The gateway is never a caller: it faces the internet, and an internal RPC takes the user it acts for in its input, past tokens and row-level security.

## Secrets

- A secret, such as a password, an API key or a private key, reaches the process as a file the deployment mounts, never in an image or a repository.
- An environment variable holds a secret only on a platform that can deliver it no other way, recorded under the plan's Decisions with the exposure it accepts: `docker inspect` and `/proc/<pid>/environ` show it to anyone who can read the container's configuration.
- Its configuration key is the file's path, named for the secret with `Path` (`jwt.privateKeyPath`, `resend.apiKeyPath`, `valkey.authentication.passwordPath`), and the reader that needs the secret loads the file (the **configuration** skill). A secret from an environment variable takes the key without `Path` (`jwt.privateKey`), read as a secret. The value never reaches a log line.

## Troubleshooting

- An internal RPC the callers map doesn't list admits every process with a certificate, so a new internal RPC lists its callers in the change that adds it ([mutual TLS](#mutual-tls)).
- A server that never bounds a connection's age keeps a renewed certificate out of its long-lived connections (the **grpc** skill's transports).

## Prerequisites

- A private certificate authority per environment, and a certificate and key per process whose DNS names include its identity; a local run uses a development authority ([mutual TLS](#mutual-tls)).
- The **executable** skill, whose composition roots build what this skill describes; the **configuration** skill, whose readers load its files; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- Issuing and renewing certificates, and the edge proxy, are the deployment's; this skill fixes what each process presents and checks.

## Instructions

Copy the checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. The **architecture** skill's Start a project, the **delivery** skill's Prepare for production, and each skill's transport lines name this skill; a new process, or a change to what one presents or admits, runs the checklist below.

### Secure a process

A new process, its certificate, the internal RPCs it calls, or a secret it reads.

```
- [ ] What each of its hops proves, from the trust model (the trust model)
- [ ] Its certificate and key from the environment's authority, its identity among the DNS names; a development authority for local runs (mutual TLS)
- [ ] Its gRPC servers and clients over mTLS from <Project>Transport's readers, the reloader in the ServiceGroup (mutual TLS; the executable skill's ServiceGroup)
- [ ] Each internal RPC it calls lists its identity among the callers, in the change that adds the call (mutual TLS)
- [ ] Each secret it reads is a mounted file, its key the file's path (secrets; the configuration skill)
- [ ] The delivery skill's Verify
```
