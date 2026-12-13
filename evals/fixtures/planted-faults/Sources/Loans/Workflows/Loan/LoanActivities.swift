package import Temporal

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// The activities `LoanWorkflow` runs.
@ActivityContainer
package struct LoanActivities {
    package struct SendOverdueNoticeInput: Codable, Sendable {
        package let loanId: UUID
        package let idempotencyKey: String

        package init(loanId: UUID, idempotencyKey: String) {
            self.loanId = loanId
            self.idempotencyKey = idempotencyKey
        }
    }

    private let emailSender: any LoanEmailSender

    package init(emailSender: any LoanEmailSender) {
        self.emailSender = emailSender
    }

    /// Tells the member their loan is overdue.
    @Activity
    package func sendOverdueNotice(input: SendOverdueNoticeInput) async throws {
        try await emailSender.sendOverdueNotice(loanId: input.loanId, idempotencyKey: input.idempotencyKey)
    }
}
