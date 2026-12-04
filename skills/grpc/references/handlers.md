# Handlers

A handler over its use case, and the conversions between Protobuf and the domain.

## A handler

```swift
package func borrowBook(
    request: Bookshelf_Loans_V1_BorrowBookRequest,
    context: ServerContext
) async throws -> Bookshelf_Loans_V1_Loan {
    let subject = try requireUser()
    let input = try BorrowBookUseCaseInput(request)

    do {
        let loan = try await borrowBookUseCase(subject: subject, input: input)
        return Bookshelf_Loans_V1_Loan(loan)
    } catch {
        switch error {
        case .invalidIdempotencyKey:
            throw RPCError(code: .invalidArgument, message: "A valid idempotency key is required.")
        case .bookNotFound:
            throw RPCError(code: .notFound, message: "The book was not found.")
        case .loanLimitReached:
            throw RPCError(code: .failedPrecondition, message: "The loan limit has been reached.")
        case .idempotencyConflict:
            throw GoogleRPCStatus(
                code: .failedPrecondition,
                message: "The idempotency key was used to borrow another book.",
                details: .errorInfo(reason: "IDEMPOTENCY_KEY_REUSED", domain: "bookshelf")
            )
        case .alreadyBorrowed:
            throw RPCError(code: .alreadyExists, message: "The member already has this book on loan.")
        case .catalogUnavailable:
            throw RPCError(code: .unavailable, message: "The catalog is unavailable.")
        case .unknown:
            throw RPCError(code: .internalError, message: "The book could not be borrowed.")
        }
    }
}
```

1. Require a caller for the caller's own and administrators' RPCs (`requireUser()`); anyone's require nothing.
2. Convert the request before the `do`: a malformed request is refused as `invalidArgument` by the conversion.
3. One `do` holds the use case call and the response's conversion, which doesn't throw, so the `do` throws the use case's error alone. Its one `catch` switches over that error, a `case` per case in the order the enum declares them (the **code-style** skill's errors).
4. No `default` (the **code-style** skill's errors), and no logging: the use case logged what happened.

## Conversions

Conversions live in `Protobuf/`, one file per type, `Type+Protobuf.swift`, as unlabeled initializers on the type being made, which also names the file:

```swift
extension BorrowBookUseCaseInput {
    init(_ request: Bookshelf_Loans_V1_BorrowBookRequest) throws {
        guard let bookID = UUID(uuidString: request.bookID) else {
            throw RPCError(code: .invalidArgument, message: "book_id must be a UUID.")
        }

        self.init(bookID: bookID, idempotencyKey: request.idempotencyKey)
    }
}

extension Bookshelf_Loans_V1_Loan {
    init(_ loan: Loan) {
        self.init()
        self.id = loan.id.uuidString.lowercased()
        self.userID = loan.userID.uuidString.lowercased()
        self.bookID = loan.bookID.uuidString.lowercased()
        self.status = Bookshelf_Loans_V1_LoanStatus(loan.status)
        self.dueDate = Google_Protobuf_Timestamp(date: loan.dueDate)
        self.creationDate = Google_Protobuf_Timestamp(date: loan.creationDate)
    }
}
```

- Into Core, a conversion refuses what the wire allows and the domain doesn't: an id that isn't a UUID, an `…_UNSPECIFIED` or unrecognized enum value, an unset message field the domain needs, such as a `Timestamp` (`hasDueDate`). An unset `optional` field becomes `nil` in the input, and a `nil` going out leaves its field unset.
- Out of Core, a conversion is total: every case of a Core enum maps to a proto value in an exhaustive `switch`, and an open set converts through its `rawValue`.
- Conversions are the only code that sees both a generated type and a Core type.
