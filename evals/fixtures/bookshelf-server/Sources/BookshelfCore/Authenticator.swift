/// Answers the user an access token names.
package protocol Authenticator: Sendable {
    func authenticate(_ token: String) async throws -> UserIdentity
}
