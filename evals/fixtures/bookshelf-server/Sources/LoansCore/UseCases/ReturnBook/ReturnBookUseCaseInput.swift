#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

package struct ReturnBookUseCaseInput: Sendable {
    package let loanId: UUID

    package init(loanId: UUID) {
        self.loanId = loanId
    }
}
