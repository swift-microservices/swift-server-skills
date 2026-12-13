package struct ListAllLoansUseCaseError: Error {
    package enum Code: Hashable, Sendable {
        case `internal`
    }

    package let code: Code
    package let cause: (any Error)?

    package init(code: Code, cause: (any Error)? = nil) {
        self.code = code
        self.cause = cause
    }
}
