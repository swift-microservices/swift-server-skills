# Consumers

A service reacts to another service's topic with an event handler, swift-events' `EventHandler`, in its Core's `Events/`, over a system use case, as an activity container is over its use cases. Catalog counts borrows:

```swift
package import Events
import LoansProtos
import Logging
import SwiftProtobuf

/// Counts each book's borrows from Loans' loan events, for the catalog's most-borrowed order.
package struct LoanEventHandler: EventHandler {
    private let recordBookBorrowUseCase: any RecordBookBorrowUseCaseProtocol

    package init(recordBookBorrowUseCase: any RecordBookBorrowUseCaseProtocol) {
        self.recordBookBorrowUseCase = recordBookBorrowUseCase
    }

    package func handle(_ event: Event) async throws {
        do {
            let loanEvent = try Bookshelf_Loans_V1_LoanEvent(serializedBytes: event.value)
            guard loanEvent.kind == .borrowed else {
                return
            }

            let input = try RecordBookBorrowUseCaseInput(loanEvent)
            try await withLogger(mergingMetadata: ["loanID": "\(input.loanID)"]) { _ in
                try await recordBookBorrowUseCase(input: input)
            }
        } catch let error as RecordBookBorrowUseCaseError {
            switch error {
            case .bookNotFound:
                return  // A book the catalog no longer holds keeps no count.
            case .unknown:
                throw error
            }
        } catch {
            Logger.current.error("Skipping a loan event that doesn't decode", metadata: ["error": "\(error)"])
        }
    }
}
```

- Returning moves past the event; throwing hands the same event over again and holds the events behind it. So a handler throws only what a retry can change.
- `handle(_:)` acts on the kinds it handles and returns on every other, later kinds included.
- Its conversion follows the **grpc** skill's conversions, in `Events/Protobuf/`, and refuses an event with `DecodingError.dataCorrupted`. An event that fails to decode, or that its conversion refuses, fails the same way every time: the last `catch` logs it and returns. That is the handler's one log line; the use case logs the rest (the **observability** skill's logging).
- It maps its use case's error as an activity does (the **temporal** skill's activities), in a `catch` that names the error's type, since the `do` also decodes: a case no retry changes returns, and every other case is rethrown.
- The use case is a system use case on the worker's database (its one role's, in a service with one), safe to run twice: its write is keyed by the fact it records, or by the event's `id` when the fact has no key of its own. `RecordBookBorrow` inserts the loan into `book_borrows`, keyed by its loan id, and raises the book's `borrow_count` only when the insert lands, in one transaction, so a redelivery and an out-of-order arrival count once.
- A reaction that waits, retries a remote call or spans services is a workflow the use case reaches with signal-with-start (the **temporal** skill's starting a run).

The driver's subscriber runs the handler over one topic, in the service's own consumer group ([the worker](transport.md#the-worker)).
