#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// A signed-in user, as every use case sees them: who they are, and in what role.
package struct UserIdentity: Equatable, Sendable {
    package let userId: UUID
    package let role: UserRole

    package init(userId: UUID, role: UserRole) {
        self.userId = userId
        self.role = role
    }
}
