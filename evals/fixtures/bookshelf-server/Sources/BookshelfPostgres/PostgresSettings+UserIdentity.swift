package import BookshelfCore
package import PersistencePostgres

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension PostgresSettings {
    /// The settings the row-level security policies read: the signed-in user's id and their role.
    package static func userIdentity(_ identity: UserIdentity) -> PostgresSettings {
        [
            "app.current_user_id": identity.userId.uuidString.lowercased(),
            "app.current_user_role": identity.role.rawValue,
        ]
    }
}
