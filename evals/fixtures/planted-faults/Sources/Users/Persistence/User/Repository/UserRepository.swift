#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

package protocol UserRepository: Sendable {
    /// Deletes the user with the id.
    func delete(id: UUID) async throws
}
