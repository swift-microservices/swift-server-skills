import BookshelfJWT
import Configuration
import JWTKit

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension UserIdentityAuthenticator {
    /// The key that verifies access tokens: the public half of the Ed25519 key that signs them.
    ///
    /// ## Configuration keys
    /// - `publicKeyPath` (string, required): the PEM file holding the public key.
    /// - `kid` (string, optional): the key's identifier, as the issuer names it in each token's header.
    init(config: ConfigReader) async throws {
        let publicKeyPath = try config.requiredString(forKey: "publicKeyPath")
        let kid = config.string(forKey: "kid").map { JWKIdentifier(string: $0) }
        let publicKey = try EdDSA.PublicKey(pem: String(contentsOfFile: publicKeyPath, encoding: .utf8))
        let keys = JWTKeyCollection()
        await keys.add(eddsa: publicKey, kid: kid)
        self.init(keys: keys)
    }
}
