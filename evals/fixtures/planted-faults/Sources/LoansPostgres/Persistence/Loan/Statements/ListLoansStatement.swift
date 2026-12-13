import LoansCore
import PostgresNIO

/// A page of the signed-in member's loans, newest first.
struct ListLoansStatement: PostgresPreparedStatement {
    static let sql = """
        SELECT id, user_id, book_id, status, due_date, creation_date
        FROM loans.loans
        ORDER BY id DESC
        LIMIT $1 OFFSET ($2 - 1) * $1
        """

    let page: Int
    let pageSize: Int

    func makeBindings() throws -> PostgresBindings {
        var bindings = PostgresBindings()
        bindings.append(pageSize)
        bindings.append(page)
        return bindings
    }

    func decodeRow(_ row: PostgresRow) throws -> Loan {
        try Loan(row: row)
    }
}
