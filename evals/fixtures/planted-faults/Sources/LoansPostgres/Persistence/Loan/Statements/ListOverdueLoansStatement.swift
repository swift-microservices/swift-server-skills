import LoansCore
import PostgresNIO

/// Every overdue loan, with its member's address.
struct ListOverdueLoansStatement: PostgresPreparedStatement {
    static let sql = """
        SELECT loans.id, users.email
        FROM loans.loans
        JOIN users.users ON users.id = loans.user_id
        WHERE loans.status = 'overdue'
        """

    func makeBindings() throws -> PostgresBindings {
        PostgresBindings()
    }

    func decodeRow(_ row: PostgresRow) throws -> String {
        try row.makeRandomAccess()["email"].decode(String.self)
    }
}
