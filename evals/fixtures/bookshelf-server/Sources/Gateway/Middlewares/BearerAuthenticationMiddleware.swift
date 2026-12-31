package import BookshelfCore
package import Hummingbird
package import HummingbirdAuth

/// Authenticates a request by the bearer token in its `Authorization` header.
package struct BearerAuthenticationMiddleware: AuthenticatorMiddleware {
    package typealias Context = IdentityRequestContext

    private let authenticator: any Authenticator

    package init(authenticator: any Authenticator) {
        self.authenticator = authenticator
    }

    package func authenticate(request: Request, context: IdentityRequestContext) async throws -> UserIdentity? {
        guard let token = request.headers.bearer?.token else {
            return nil
        }

        do {
            return try await authenticator.authenticate(token)
        } catch {
            throw HTTPError(.unauthorized, message: "Invalid or expired token.")
        }
    }
}
