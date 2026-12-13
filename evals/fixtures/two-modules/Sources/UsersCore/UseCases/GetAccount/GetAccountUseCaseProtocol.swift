package import BookshelfCore

package protocol GetAccountUseCaseProtocol: Sendable {
    /// Answers the signed-in member's account.
    func callAsFunction(subject: UserIdentity) async throws(GetAccountUseCaseError) -> User
}
