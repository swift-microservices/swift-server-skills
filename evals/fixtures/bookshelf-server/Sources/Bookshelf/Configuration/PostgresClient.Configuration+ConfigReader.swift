import Configuration
import NIOSSL
import PostgresNIO

extension PostgresClient.Configuration {
    /// How one database role connects.
    ///
    /// ## Configuration keys
    /// - `host`, `database`, `user` (string, required): the server and the role.
    /// - `port` (int, required): the server's port.
    /// - `password` (string, required, secret): the role's password.
    /// - `tls.mode` (string, required): `require` connects only over TLS, verifying the server's
    ///   certificate chain and that it names `host`; `disable` connects without TLS.
    /// - `tls.trustRootsPath` (string, optional, default: the system's trust roots): a PEM file of
    ///   the authorities that sign the server's certificate.
    init(config: ConfigReader) throws {
        let host = try config.requiredString(forKey: "host")
        let port = try config.requiredInt(forKey: "port")
        let database = try config.requiredString(forKey: "database")
        let user = try config.requiredString(forKey: "user")
        let password = try config.requiredString(forKey: "password", isSecret: true)
        let tlsMode = try config.requiredString(forKey: "tls.mode", as: TLSMode.self)

        var tlsConfiguration = TLSConfiguration.makeClientConfiguration()
        if let trustRootsPath = config.string(forKey: "tls.trustRootsPath") {
            tlsConfiguration.trustRoots = .file(trustRootsPath)
        }

        self.init(
            host: host,
            port: port,
            username: user,
            password: password,
            database: database,
            tls: tlsMode == .require ? .require(tlsConfiguration) : .disable
        )
    }

    /// What `tls.mode` may say.
    private enum TLSMode: String {
        case require
        case disable
    }
}
