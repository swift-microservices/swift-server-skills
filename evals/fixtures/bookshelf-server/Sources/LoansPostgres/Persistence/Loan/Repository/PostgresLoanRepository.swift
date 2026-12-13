import Loans
import LoansCore
import Logging
import PostgresNIO

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

struct PostgresLoanRepository: LoanRepository {
    let connection: PostgresConnection

    func loan(id: UUID) async throws -> Loan? {
        let statement = FindLoanByIDStatement(id: id)
        let rows = try await connection.execute(statement, logger: Logger.current)
        for try await loan in rows {
            return loan
        }
        return nil
    }

    func markReturned(id: UUID) async throws -> Loan? {
        let statement = MarkLoanReturnedStatement(id: id)
        let rows = try await connection.execute(statement, logger: Logger.current)
        for try await loan in rows {
            return loan
        }
        return nil
    }
}
