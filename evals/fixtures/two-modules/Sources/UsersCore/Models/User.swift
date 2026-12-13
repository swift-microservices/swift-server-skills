#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// A person's account.
package struct User: Equatable, Sendable {
    package let id: UUID
    package let email: String
    package let name: String

    package init(id: UUID, email: String, name: String) {
        self.id = id
        self.email = email
        self.name = name
    }
}
