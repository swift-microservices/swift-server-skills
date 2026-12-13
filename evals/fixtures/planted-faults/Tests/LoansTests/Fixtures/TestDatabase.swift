import BookshelfCore
import Foundation
import Loans
import LoansCore
import Persistence
import Testing

/// A database whose every transaction reaches the same repository.
struct TestDatabase: Database {
    let scope: TestScope

    init(loanRepository: LoanRepositoryStub) {
        self.scope = TestScope(loanRepository: loanRepository)
    }

    func withTransaction<T: Sendable>(_ operation: (TestScope) async throws -> T) async throws -> T {
        try await operation(scope)
    }
}

struct TestScope: ReturnBookUseCaseScope {
    let loanRepository: any LoanRepository
}

/// Answers each call the way a test chooses; a call the test didn't choose fails it.
struct LoanRepositoryStub: LoanRepository {
    var onLoan: @Sendable (UUID) async throws -> Loan? = { _ in
        Issue.record("Unexpected call to loan(id:)")
        return nil
    }
    var onMarkReturned: @Sendable (UUID) async throws -> Loan? = { _ in
        Issue.record("Unexpected call to markReturned(id:)")
        return nil
    }

    func loan(id: UUID) async throws -> Loan? {
        try await onLoan(id)
    }

    func loans(page: Int, pageSize: Int) async throws -> [Loan] {
        Issue.record("Unexpected call to loans(page:pageSize:)")
        return []
    }

    func allLoans(page: Int, pageSize: Int) async throws -> Page<Loan> {
        Issue.record("Unexpected call to allLoans(page:pageSize:)")
        return Page(items: [], page: page, pageSize: pageSize, totalCount: 0)
    }

    func deleteAll(userId: UUID) async throws {
        Issue.record("Unexpected call to deleteAll(userId:)")
    }

    func markReturned(id: UUID) async throws -> Loan? {
        try await onMarkReturned(id)
    }
}

func makeLoan(userId: UUID = UUID(), status: LoanStatus = .active) -> Loan {
    Loan(
        id: UUID(),
        userId: userId,
        bookId: UUID(),
        status: status,
        dueDate: Date(timeIntervalSince1970: 1_800_000_000),
        creationDate: Date(timeIntervalSince1970: 1_798_000_000)
    )
}
