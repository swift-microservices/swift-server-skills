package import Loans
package import PersistencePostgres
package import PostgresNIO

/// One transaction, and the repositories built on its connection.
package struct PostgresLoansScope:
    PostgresScope,
    ReturnBookUseCaseScope,
    CloseAccountUseCaseScope,
    ListAllLoansUseCaseScope,
    ListLoansUseCaseScope
{
    package let loanRepository: any LoanRepository

    package init(connection: PostgresConnection) {
        self.loanRepository = PostgresLoanRepository(connection: connection)
    }
}
