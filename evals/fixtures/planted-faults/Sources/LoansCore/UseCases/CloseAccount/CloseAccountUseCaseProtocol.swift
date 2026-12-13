package import BookshelfCore

package protocol CloseAccountUseCaseProtocol: Sendable {
    /// Closes the signed-in member's account.
    func callAsFunction(subject: UserIdentity) async throws(CloseAccountUseCaseError)
}
