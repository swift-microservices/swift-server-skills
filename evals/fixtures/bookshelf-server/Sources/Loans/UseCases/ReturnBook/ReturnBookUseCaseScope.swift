/// What `ReturnBookUseCase` may reach.
package protocol ReturnBookUseCaseScope: Sendable {
    var loanRepository: any LoanRepository { get }
}
