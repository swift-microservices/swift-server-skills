# Consumers

How a service reacts to another service's topic: its event handler, the system use case the handler runs, and what the handler skips.

A service reacts to another service's topic with a handler in its XKafka, swift-events' `EventHandler`, over a system use case, as an activity container is over its use cases. Catalog counts borrows:

```swift
package import CatalogCore
package import Events
import LoansProtos
package import Logging
import SwiftProtobuf

/// Counts each book's borrows from Loans' loan events, for the catalog's most-borrowed order.
package struct LoanEventHandler: EventHandler {
    private let recordBookBorrowUseCase: any RecordBookBorrowUseCaseProtocol
    private let logger: Logger

    package init(recordBookBorrowUseCase: any RecordBookBorrowUseCaseProtocol, logger: Logger) {
        self.recordBookBorrowUseCase = recordBookBorrowUseCase
        self.logger = logger
    }

    package func handle(_ event: Event) async throws {
        do {
            let loanEvent = try Bookshelf_Loans_V1_LoanEvent(serializedBytes: event.value)
            guard loanEvent.kind == .borrowed else {
                return
            }

            let input = try RecordBookBorrowUseCaseInput(loanEvent)
            try await recordBookBorrowUseCase(input: input)
        } catch let error as RecordBookBorrowUseCaseError {
            switch error {
            case .bookNotFound:
                return  // A book the catalog no longer holds keeps no count.
            case .unknown:
                throw error
            }
        } catch {
            logger.error("Skipping a loan event that doesn't decode", metadata: ["error": "\(error)"])
        }
    }
}
```

- Returning moves past the event, and throwing hands the same event over again, with nothing behind it read until the handler returns. So a handler throws only what a retry can change.
- `handle(_:)` acts on the kinds it handles and returns on every other, those added after it was written included.
- Its conversion follows the **grpc** skill's conversions, in XKafka's `Protobuf/`, and refuses an event with `DecodingError.dataCorrupted`, since XKafka doesn't import GRPCCore's `RPCError`. An event that doesn't decode, or that its conversion refuses, never will: the last `catch` logs it and returns, which is the handler's only log line, since the use case logged the rest.
- It maps its use case's error as an activity does (the **temporal** skill's activities), in a `catch` that names the error's type, since the `do` also decodes: a case no retry changes returns, and every other case is rethrown.
- The use case is a system use case on the worker's database (its one role's, in a service with one), safe to run twice: its write is keyed by the fact it records, or by the event's `id` when the fact has no key of its own. `RecordBookBorrow` inserts the loan into `book_borrows`, keyed by its loan id, and raises the book's `borrow_count` only when the insert lands, in one transaction, so a redelivery and an out-of-order arrival count once.
- A reaction that waits, retries a remote call or spans services is a workflow the use case starts, by an id that names the event, with the policies an event's start takes (the **temporal** skill's starting a run).

The driver's subscriber runs the handler over one topic, in the service's own consumer group, and records an event as handled only once `handle(_:)` returns, so a restart never moves past an event the handler hasn't finished ([the worker](transport.md#the-worker)).
