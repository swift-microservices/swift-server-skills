import LoansCore
import PostgresNIO

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension Loan {
    /// A loan from the columns every loan statement returns, in their order.
    init(row: PostgresRow) throws {
        let (id, userID, bookID, rawStatus, dueDate, creationDate) = try row.decode(
            (UUID, UUID, UUID, String, Date, Date).self
        )
        guard let status = LoanStatus(rawValue: rawStatus) else {
            throw PostgresDecodingError.Code.failure
        }

        self.init(id: id, userID: userID, bookID: bookID, status: status, dueDate: dueDate, creationDate: creationDate)
    }
}
