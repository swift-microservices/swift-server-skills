import Loans
import Logging

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Stands in for the email provider until its account exists.
struct LoggingLoanEmailSender: LoanEmailSender {
    func sendAccountClosedNotice(to userId: UUID) async throws {
        Logger.current.info("Account closed notice")
    }

    func sendOverdueNotice(loanId: UUID, idempotencyKey: String) async throws {
        Logger.current.info("Overdue notice")
    }
}
