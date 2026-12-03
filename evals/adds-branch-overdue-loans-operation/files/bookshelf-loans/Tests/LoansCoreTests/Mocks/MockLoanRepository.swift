import LoansCore

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Answers reads from the loans it was given, or throws the error it was given.
struct MockLoanRepository: LoanRepository {
    var existingLoans: [Loan] = []
    var error: (any Error)?

    func create(_ command: CreateLoanCommand) async throws -> Loan {
        if let error {
            throw error
        }

        return Loan(
            id: UUID(),
            userID: command.userID,
            bookID: command.bookID,
            status: .active,
            dueDate: command.dueDate,
            creationDate: .now
        )
    }

    func loans(userID: UUID, page: Int, pageSize: Int) async throws -> Page<Loan> {
        if let error {
            throw error
        }

        let loans = existingLoans.filter { loan in
            loan.userID == userID
        }
        return Page(items: loans, page: page, pageSize: pageSize, totalCount: loans.count)
    }

    func loans(pageToken: UUID?, pageSize: Int) async throws -> KeyedPage<Loan> {
        if let error {
            throw error
        }

        return KeyedPage(items: existingLoans, nextPageToken: nil)
    }
}
