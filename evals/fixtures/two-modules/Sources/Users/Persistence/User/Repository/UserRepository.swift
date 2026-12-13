package import UsersCore

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

package protocol UserRepository: Sendable {
    /// The user with the id, or `nil` when there is none.
    func user(id: UUID) async throws -> User?
}
