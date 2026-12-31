package import BookshelfCore
package import JWTKit

/// Verifies an access token and answers the user it names.
package struct UserIdentityAuthenticator: Authenticator {
    private let keys: JWTKeyCollection

    package init(keys: JWTKeyCollection) {
        self.keys = keys
    }

    package func authenticate(_ token: String) async throws -> UserIdentity {
        let payload = try await keys.verify(token, as: JWTUserIdentity.self, iteratingKeys: true)
        return UserIdentity(userId: payload.sub, role: UserRole(rawValue: payload.role))
    }
}
