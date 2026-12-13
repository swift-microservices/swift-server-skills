#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// The emails Loans sends.
package protocol LoanEmailSender: Sendable {
    func sendAccountClosedNotice(to userId: UUID) async throws
    func sendOverdueNotice(loanId: UUID, idempotencyKey: String) async throws
}
