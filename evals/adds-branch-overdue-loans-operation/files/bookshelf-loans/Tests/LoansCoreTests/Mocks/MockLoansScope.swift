import LoansCore

struct MockLoansScope: ListLoansUseCaseScope, ListAllLoansUseCaseScope {
    let loanRepository: any LoanRepository
}
