#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

package struct ListAllLoansUseCaseInput: Sendable {
    /// The last loan of the previous page, or `nil` for the first page.
    package let pageToken: UUID?
    package let pageSize: Int

    package init(pageToken: UUID?, pageSize: Int) {
        self.pageToken = pageToken
        self.pageSize = pageSize
    }
}
