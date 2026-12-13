/// Why returning a book failed.
///
/// `code` is what callers decide on, and `cause` is the error that made it fail, if another one did.
package struct ReturnBookUseCaseError: Error {
    package enum Code: Hashable, Sendable {
        /// The member has no loan with the id.
        case loanNotFound
        /// The loan was returned before.
        case alreadyReturned
        /// The database or another dependency failed; `cause` says how.
        case `internal`
    }

    package let code: Code
    package let cause: (any Error)?

    package init(code: Code, cause: (any Error)? = nil) {
        self.code = code
        self.cause = cause
    }
}
