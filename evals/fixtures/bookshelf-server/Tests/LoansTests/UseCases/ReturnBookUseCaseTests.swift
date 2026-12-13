import BookshelfCore
import Foundation
import Loans
import LoansCore
import Testing

struct ReturnBookUseCaseTests {
    let subject = UserIdentity(userId: UUID(), role: .user)

    @Test func anotherMembersLoanIsNotFound() async {
        let loan = makeLoan()
        var repository = LoanRepositoryStub()
        repository.onLoan = { _ in loan }
        let useCase = ReturnBookUseCase(database: TestDatabase(loanRepository: repository))

        let input = ReturnBookUseCaseInput(loanId: loan.id)
        let error = await #expect(throws: ReturnBookUseCaseError.self) {
            try await useCase(subject: subject, input: input)
        }

        #expect(error?.code == .loanNotFound)
    }
}
