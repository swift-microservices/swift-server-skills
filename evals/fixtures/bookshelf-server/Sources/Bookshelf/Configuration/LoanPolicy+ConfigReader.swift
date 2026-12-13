import Configuration
import Loans

extension LoanPolicy {
    /// How long a loan runs, and how many a member may hold.
    ///
    /// ## Configuration keys
    /// - `maximumActiveLoans` (int, required): the loans a member may hold at once.
    /// - `loanPeriodSeconds` (int, required): how long a loan runs.
    init(config: ConfigReader) throws {
        let maximumActiveLoans = try config.requiredInt(forKey: "maximumActiveLoans")
        let loanPeriod = try config.requiredInt(forKey: "loanPeriodSeconds", as: Duration.self)
        self.init(maximumActiveLoans: maximumActiveLoans, loanPeriod: loanPeriod)
    }
}
