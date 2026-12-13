import LoansCore
import PostgresNIO

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Marks a loan returned; one already returned updates no row.
struct MarkLoanReturnedStatement: PostgresPreparedStatement {
    static let sql = """
        UPDATE loans.loans
        SET status = 'returned'
        WHERE id = $1 AND status <> 'returned'
        RETURNING id, user_id, book_id, status, due_date, creation_date
        """

    let id: UUID

    func makeBindings() throws -> PostgresBindings {
        var bindings = PostgresBindings()
        bindings.append(id)
        return bindings
    }

    func decodeRow(_ row: PostgresRow) throws -> Loan {
        try Loan(row: row)
    }
}
