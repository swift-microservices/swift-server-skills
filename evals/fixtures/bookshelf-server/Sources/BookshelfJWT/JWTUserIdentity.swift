package import JWTKit

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// An access token's payload: who the user is, in what role, and until when.
package struct JWTUserIdentity: JWTPayload {
    package let sub: UUID
    package let role: String
    package let exp: ExpirationClaim

    package func verify(using algorithm: some JWTAlgorithm) throws {
        try exp.verifyNotExpired()
    }
}
