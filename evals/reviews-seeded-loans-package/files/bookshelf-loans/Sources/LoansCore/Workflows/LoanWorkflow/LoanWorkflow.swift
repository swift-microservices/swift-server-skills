package import Temporal

#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// A loan from borrowing to its due date: a book still out then makes the loan overdue.
@Workflow
package struct LoanWorkflow {
    package struct Input: Codable, Sendable {
        package let loanID: UUID
        package let dueDate: Date

        package init(loanID: UUID, dueDate: Date) {
            self.loanID = loanID
            self.dueDate = dueDate
        }
    }

    private var isDueDateExtended = false

    package mutating func run(context: WorkflowContext<Self>, input: Input) async throws {
        let markOverdueInput = LoanActivities.MarkOverdueInput(loanID: input.loanID)
        var markOverdueOutput = LoanActivities.MarkOverdueOutput.notDue(until: input.dueDate)
        while case .notDue(let dueDate) = markOverdueOutput {
            isDueDateExtended = false
            let timeUntilDue = dueDate.timeIntervalSince(context.now)
            let secondsToWait = max(timeUntilDue, 0)
            do {
                try await context.timeout(for: .seconds(secondsToWait)) {
                    try await context.condition { $0.isDueDateExtended }
                }
            } catch is CanceledError {
                // The due date came first.
            }

            markOverdueOutput = try await context.executeActivity(
                LoanActivities.Activities.MarkOverdue.self,
                options: .database,
                input: markOverdueInput
            )
        }
    }

    /// Ends the wait, so the run reads the due date an extension moved.
    @WorkflowSignal
    package mutating func extendDueDate(input: Void) {
        isDueDateExtended = true
    }
}
