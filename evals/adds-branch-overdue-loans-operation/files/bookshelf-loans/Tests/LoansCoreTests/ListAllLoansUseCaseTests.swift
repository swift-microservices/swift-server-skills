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

struct ListAllLoansUseCaseTests {
    private let logger = Logger(label: "test")
    private let loan = Loan(
        id: UUID(),
        userID: UUID(),
        bookID: UUID(),
        status: .active,
        dueDate: Date.now.addingTimeInterval(1_209_600),
        creationDate: .now
    )

    private func subject(role: UserRole) -> UserIdentity {
        UserIdentity(
            userID: UUID(),
            role: role,
            organizationID: nil,
            issuer: "bookshelf-identity",
            issueDate: .now,
            expirationDate: Date.now.addingTimeInterval(900)
        )
    }

    @Test("Answers an administrator with every member's loans")
    func listsEveryLoan() async throws {
        let loanRepository = MockLoanRepository(existingLoans: [loan])
        let scope = MockLoansScope(loanRepository: loanRepository)
        let database = MockDatabase(scope: scope)
        let listAllLoans = ListAllLoansUseCase(database: database, logger: logger)
        let administrator = subject(role: .admin)
        let input = ListAllLoansUseCaseInput(pageToken: nil, pageSize: 20)

        let page = try await listAllLoans(subject: administrator, input: input)

        #expect(page.items == [loan])
        #expect(page.nextPageToken == nil)
    }

    @Test("Refuses a caller who isn't an administrator", arguments: [UserRole.user, UserRole.librarian])
    func refusesOtherRoles(role: UserRole) async {
        let loanRepository = MockLoanRepository(existingLoans: [loan])
        let scope = MockLoansScope(loanRepository: loanRepository)
        let database = MockDatabase(scope: scope)
        let listAllLoans = ListAllLoansUseCase(database: database, logger: logger)
        let caller = subject(role: role)
        let input = ListAllLoansUseCaseInput(pageToken: nil, pageSize: 20)

        await #expect(throws: ListAllLoansUseCaseError.forbidden) {
            try await listAllLoans(subject: caller, input: input)
        }
    }

    @Test("Maps a failure it doesn't know to unknown")
    func mapsUnknownFailure() async {
        let loanRepository = MockLoanRepository(error: TestFailure())
        let scope = MockLoansScope(loanRepository: loanRepository)
        let database = MockDatabase(scope: scope)
        let listAllLoans = ListAllLoansUseCase(database: database, logger: logger)
        let administrator = subject(role: .admin)
        let input = ListAllLoansUseCaseInput(pageToken: nil, pageSize: 20)

        await #expect(throws: ListAllLoansUseCaseError.unknown) {
            try await listAllLoans(subject: administrator, input: input)
        }
    }
}
