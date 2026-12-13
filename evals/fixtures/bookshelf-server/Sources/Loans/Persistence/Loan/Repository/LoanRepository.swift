package import LoansCore

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

package protocol LoanRepository: Sendable {
    /// The loan with the id, or `nil` when there is none.
    func loan(id: UUID) async throws -> Loan?
    /// Marks the loan returned and returns it, or `nil` when it already was.
    ///
    /// Its own verb, since a return moves a loan's state once.
    func markReturned(id: UUID) async throws -> Loan?
}
