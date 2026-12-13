import LoansCore
import PostgresNIO

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension Loan {
    init(row: PostgresRow) throws {
        let (id, userId, bookId, status, dueDate, creationDate) = try row.decode(
            (UUID, UUID, UUID, LoanStatus, Date, Date).self
        )
        self.init(id: id, userId: userId, bookId: bookId, status: status, dueDate: dueDate, creationDate: creationDate)
    }
}
