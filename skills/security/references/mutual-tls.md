# Mutual TLS

How a process's gRPC transports prove both ends: `<Project>Transport`'s readers, the certificate reloader, and the interceptor that admits an internal RPC's callers. Who proves what on each hop is `SKILL.md`'s trust model.

## The readers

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

## Internal callers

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
