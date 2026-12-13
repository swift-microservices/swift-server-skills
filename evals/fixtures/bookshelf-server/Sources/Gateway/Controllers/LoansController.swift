import BookshelfCore
package import Hummingbird
package import LoansCore

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// The `/v1/loans` resource: the signed-in member's loans.
package struct LoansController: Sendable {
    private let returnBookUseCase: any ReturnBookUseCaseProtocol

    package init(returnBookUseCase: any ReturnBookUseCaseProtocol) {
        self.returnBookUseCase = returnBookUseCase
    }

    package func addUserRoutes(to group: RouterGroup<UserRequestContext>) {
        group.post(":id/return", use: returnBook)
    }

    private func returnBook(
        request: Request,
        context: UserRequestContext
    ) async throws -> Components.Schemas.LoanResponse {
        let loanId = try context.parameters.require("id", as: UUID.self)
        let input = ReturnBookUseCaseInput(loanId: loanId)
        do {
            let loan = try await returnBookUseCase(subject: context.identity, input: input)
            return Components.Schemas.LoanResponse(loan)
        } catch {
            switch error.code {
            case .loanNotFound:
                throw HTTPError(.notFound, message: "You have no loan with this id.")
            case .alreadyReturned:
                throw HTTPError(.conflict, message: "This loan was already returned.")
            case .internal:
                throw error
            }
        }
    }
}
