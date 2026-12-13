#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// How long a loan runs, and how many a member may hold.
package struct LoanPolicy: Equatable, Sendable {
    package let maximumActiveLoans: Int
    package let loanPeriod: Duration

    package init(maximumActiveLoans: Int, loanPeriod: Duration) {
        self.maximumActiveLoans = maximumActiveLoans
        self.loanPeriod = loanPeriod
    }

    /// When a loan made at `date` is due.
    package func dueDate(from date: Date) -> Date {
        date.addingTimeInterval(loanPeriod / .seconds(1))
    }
}
