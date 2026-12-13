import Hummingbird
import LoansCore

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension Components.Schemas.LoanResponse: ResponseCodable {
    init(_ loan: Loan) {
        self.init(
            id: loan.id.uuidString.lowercased(),
            bookId: loan.bookId.uuidString.lowercased(),
            status: loan.status.rawValue,
            dueDate: loan.dueDate
        )
    }
}
