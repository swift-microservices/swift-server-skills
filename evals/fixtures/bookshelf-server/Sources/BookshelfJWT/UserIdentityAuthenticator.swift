package import Authentication
package import AuthenticationJWT
package import BookshelfCore

/// Verifies an access token and answers the user it names.
package struct UserIdentityAuthenticator: Authenticator {
    private let authenticator: JWTAuthenticator<JWTUserIdentity>

    package init(authenticator: JWTAuthenticator<JWTUserIdentity>) {
        self.authenticator = authenticator
    }

    package func authenticate(_ token: String) async throws -> UserIdentity {
        let payload = try await authenticator.authenticate(token)
        return UserIdentity(userId: payload.sub, role: UserRole(rawValue: payload.role))
    }
}
