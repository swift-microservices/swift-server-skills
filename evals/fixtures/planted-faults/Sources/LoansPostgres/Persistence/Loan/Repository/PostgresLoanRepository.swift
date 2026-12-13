import AsyncAlgorithms
import BookshelfCore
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

    func loans(page: Int, pageSize: Int) async throws -> [Loan] {
        let statement = ListLoansStatement(page: page, pageSize: pageSize)
        let rows = try await connection.execute(statement, logger: Logger.current)
        return try await Array(rows)
    }

    func allLoans(page: Int, pageSize: Int) async throws -> Page<Loan> {
        let statement = ListLoansStatement(page: page, pageSize: pageSize)
        let rows = try await connection.execute(statement, logger: Logger.current)
        let loans = try await Array(rows)

        let countRows = try await connection.query("SELECT count(*) FROM loans.loans", logger: Logger.current)
        for try await totalCount in countRows.decode(Int.self) {
            return Page(items: loans, page: page, pageSize: pageSize, totalCount: totalCount)
        }
        return Page(items: loans, page: page, pageSize: pageSize, totalCount: 0)
    }

    func deleteAll(userId: UUID) async throws {
        _ = try await connection.query("DELETE FROM loans.loans WHERE user_id = \(userId)", logger: Logger.current)
    }
}
