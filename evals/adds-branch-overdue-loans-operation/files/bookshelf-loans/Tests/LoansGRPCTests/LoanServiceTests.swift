import Authentication
import BookshelfAuthentication
import GRPCCore
import LoansCore
import LoansGRPC
import LoansProtos
import OperationContext
import Testing

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

struct LoanServiceTests {
    private let context = ServerContext(
        descriptor: Bookshelf_Loans_V1_LoanService.Method.ListAllLoans.descriptor,
        remotePeer: "in-process",
        localPeer: "in-process",
        cancellation: ServerContext.RPCCancellationHandle()
    )
    private let identity = UserIdentity(
        userID: UUID(),
        role: .admin,
        organizationID: nil,
        issuer: "bookshelf-identity",
        issueDate: .now,
        expirationDate: Date.now.addingTimeInterval(900)
    )

    private func withCaller<T: Sendable>(_ operation: () async throws -> T) async throws -> T {
        var operationContext = OperationContext()
        operationContext.user = Principal(identity: identity, credential: "token")
        return try await OperationContext.withContext(operationContext, operation: operation)
    }

    // MARK: - ListAllLoans

    @Test("Answers the page the use case returns")
    func listsAllLoans() async throws {
        let loan = Loan(
            id: UUID(),
            userID: UUID(),
            bookID: UUID(),
            status: .overdue,
            dueDate: .now,
            creationDate: .now
        )
        let listAllLoansUseCase = MockListAllLoansUseCase(loans: [loan])
        let service = LoanService(listLoansUseCase: MockListLoansUseCase(), listAllLoansUseCase: listAllLoansUseCase)
        let request = Bookshelf_Loans_V1_ListAllLoansRequest()

        let response = try await withCaller {
            try await service.listAllLoans(request: request, context: context)
        }

        #expect(response.loans.map(\.id) == [loan.id.uuidString.lowercased()])
        #expect(response.nextPageToken.isEmpty)
    }

    @Test("Requires a caller")
    func listAllLoansRequiresCaller() async {
        let service = LoanService(
            listLoansUseCase: MockListLoansUseCase(),
            listAllLoansUseCase: MockListAllLoansUseCase()
        )
        let request = Bookshelf_Loans_V1_ListAllLoansRequest()

        let error = await #expect(throws: RPCError.self) {
            try await service.listAllLoans(request: request, context: context)
        }

        #expect(error?.code == .unauthenticated)
    }

    @Test("Refuses a page token that isn't a UUID")
    func listAllLoansRefusesMalformedPageToken() async {
        let service = LoanService(
            listLoansUseCase: MockListLoansUseCase(),
            listAllLoansUseCase: MockListAllLoansUseCase()
        )
        var request = Bookshelf_Loans_V1_ListAllLoansRequest()
        request.pageToken = "not-a-token"

        let error = await #expect(throws: RPCError.self) {
            try await withCaller {
                try await service.listAllLoans(request: request, context: context)
            }
        }

        #expect(error?.code == .invalidArgument)
    }

    @Test(
        "Maps each of the use case's errors to its status",
        arguments: [
            (ListAllLoansUseCaseError.forbidden, RPCError.Code.permissionDenied),
            (ListAllLoansUseCaseError.unknown, RPCError.Code.internalError),
        ]
    )
    func listAllLoansMapsErrors(useCaseError: ListAllLoansUseCaseError, code: RPCError.Code) async {
        let listAllLoansUseCase = MockListAllLoansUseCase(error: useCaseError)
        let service = LoanService(listLoansUseCase: MockListLoansUseCase(), listAllLoansUseCase: listAllLoansUseCase)
        let request = Bookshelf_Loans_V1_ListAllLoansRequest()

        let error = await #expect(throws: RPCError.self) {
            try await withCaller {
                try await service.listAllLoans(request: request, context: context)
            }
        }

        #expect(error?.code == code)
    }

    // MARK: - ListLoans

    @Test("Maps the use case's unknown to an internal error")
    func listLoansMapsUnknown() async {
        let listLoansUseCase = MockListLoansUseCase(error: .unknown)
        let service = LoanService(listLoansUseCase: listLoansUseCase, listAllLoansUseCase: MockListAllLoansUseCase())
        let request = Bookshelf_Loans_V1_ListLoansRequest()

        let error = await #expect(throws: RPCError.self) {
            try await withCaller {
                try await service.listLoans(request: request, context: context)
            }
        }

        #expect(error?.code == .internalError)
    }
}
