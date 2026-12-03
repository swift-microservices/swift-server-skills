import BookshelfAuthentication
import BookshelfTesting
import LoansCore
import Logging
import Testing

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

struct ListLoansUseCaseTests {
    private let logger = Logger(label: "test")
    private let subject = UserIdentity(
        userID: UUID(),
        role: .user,
        organizationID: nil,
        issuer: "bookshelf-identity",
        issueDate: .now,
        expirationDate: Date.now.addingTimeInterval(900)
    )

    @Test("Answers the subject with a page of their own loans")
    func listsSubjectsLoans() async throws {
        let loan = Loan(
            id: UUID(),
            userID: subject.userID,
            bookID: UUID(),
            status: .active,
            dueDate: Date.now.addingTimeInterval(1_209_600),
            creationDate: .now
        )
        let loanRepository = MockLoanRepository(existingLoans: [loan])
        let scope = MockLoansScope(loanRepository: loanRepository)
        let database = MockDatabase(scope: scope)
        let listLoans = ListLoansUseCase(database: database, logger: logger)
        let input = ListLoansUseCaseInput(page: 1, pageSize: 20)

        let page = try await listLoans(subject: subject, input: input)

        #expect(page.items == [loan])
        #expect(page.totalCount == 1)
    }

    @Test("Maps a failure it doesn't know to unknown")
    func mapsUnknownFailure() async {
        let loanRepository = MockLoanRepository(error: TestFailure())
        let scope = MockLoansScope(loanRepository: loanRepository)
        let database = MockDatabase(scope: scope)
        let listLoans = ListLoansUseCase(database: database, logger: logger)
        let input = ListLoansUseCaseInput(page: 1, pageSize: 20)

        await #expect(throws: ListLoansUseCaseError.unknown) {
            try await listLoans(subject: subject, input: input)
        }
    }
}
