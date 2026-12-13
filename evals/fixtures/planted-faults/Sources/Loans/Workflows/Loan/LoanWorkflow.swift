package import Temporal

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// A loan from borrowing to its due date, when a book still out makes it overdue.
@Workflow
package struct LoanWorkflow {
    package struct Input: Codable, Sendable {
        package let loanId: UUID
        package let dueDate: Date

        package init(loanId: UUID, dueDate: Date) {
            self.loanId = loanId
            self.dueDate = dueDate
        }
    }

    package func run(context: WorkflowContext<Self>, input: Input) async throws {
        let seconds = input.dueDate.timeIntervalSince(Date.now)
        try await context.sleep(for: .seconds(seconds))

        try await context.executeActivity(
            LoanActivities.Activities.SendOverdueNotice.self,
            options: .email,
            input: LoanActivities.SendOverdueNoticeInput(loanId: input.loanId, idempotencyKey: UUID().uuidString)
        )
    }
}
