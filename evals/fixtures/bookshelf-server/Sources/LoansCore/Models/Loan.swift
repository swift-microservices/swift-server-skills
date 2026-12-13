#if canImport(FoundationEssentials)
package import FoundationEssentials
#else
package import Foundation
#endif

/// A member's loan of a book.
package struct Loan: Equatable, Sendable {
    package let id: UUID
    package let userId: UUID
    package let bookId: UUID
    package let status: LoanStatus
    package let dueDate: Date
    package let creationDate: Date

    package init(id: UUID, userId: UUID, bookId: UUID, status: LoanStatus, dueDate: Date, creationDate: Date) {
        self.id = id
        self.userId = userId
        self.bookId = bookId
        self.status = status
        self.dueDate = dueDate
        self.creationDate = creationDate
    }
}
