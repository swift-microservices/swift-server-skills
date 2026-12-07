# Mutual TLS

How a process's gRPC transports prove both ends: `<Project>Transport`'s readers, the certificate reloader, and what each hop between microservices' processes proves. Who proves what on every other hop is `SKILL.md`'s trust model.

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

- The server checks a client's chain against the trust roots, and the client checks the server's chain and hostname. The client's reader, on `HTTP2ClientTransport.Posix.TransportSecurity`, differs in one line: `$0.serverCertificateVerification = .fullVerification`.
- The root sets the reloader configuration's `logger` and an `onCertificateLoadFailed` that logs a warning (the **configuration** skill), builds the reloader with `makeReloaderValidatingSources(configuration:)`, so missing, malformed or mismatched files fail startup, and runs it in the `ServiceGroup` (the **executable** skill's ServiceGroup).
- One reloader per certificate pair: the process's pair under `tls` for gRPC, and any pair the plan's answers give Temporal or Postgres under that connection's scope (`temporal.tls`).
- A new trust root joins every trust bundle beside the old one, and each process restarts to read it, before any pair it signs is mounted; the old root leaves once no mounted pair chains to it.
- A local run uses the same mTLS, with a development authority and pairs whose DNS names hold the production identities.

## Between services

In microservices every gRPC connection between processes is mutual TLS against the environment's authority:

| Hop | Proves |
|---|---|
| The gateway to a service's `XService`, with the caller's token | Both processes by certificate; the user by the token, verified again by the service |
| A service or worker to another's `XInternalService` | Both processes by certificate; the request names the user it acts for |

- Between processes the certificate is the whole admission: every process the environment's authority signed may call any `XInternalService` RPC.
- An internal RPC takes business input and enforces the resource's rules itself.
- The gateway calls only `XService`: it faces the internet, and an internal RPC takes the user it acts for in its input, past tokens and row-level security.
