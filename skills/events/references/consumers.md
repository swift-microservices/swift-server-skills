# Consumers

How a service reacts to another service's topic: its event handler, the system use case the handler runs, and `EventConsumer`.

A service reacts to another service's topic with a handler in its XKafka, over a system use case, as an activity container is over its use cases. Catalog counts borrows:

```swift
package import BookshelfEvents
package import CatalogCore
package import LoansProtos

/// Counts each book's borrows from Loans' loan events, for the catalog's most-borrowed order.
package struct LoanEventHandler: EventHandler {
    private let recordBookBorrowUseCase: any RecordBookBorrowUseCaseProtocol

    package init(recordBookBorrowUseCase: any RecordBookBorrowUseCaseProtocol) {
        self.recordBookBorrowUseCase = recordBookBorrowUseCase
    }

    package func receive(_ event: Bookshelf_Loans_V1_LoanEvent) async throws {
        guard event.kind == .borrowed else {
            return
        }

        let input = try RecordBookBorrowUseCaseInput(event)

        do {
            try await recordBookBorrowUseCase(input: input)
        } catch {
            switch error {
            case .bookNotFound:
                return  // A book the catalog no longer holds keeps no count.
            case .unknown:
                throw error
            }
        }
    }
}
```

- `receive(_:)` acts on the kinds it handles and returns on every other, those added after it was written included.
- Its conversion follows the **grpc** skill's conversions, in XKafka's `Protobuf/`, and refuses a malformed event with `EventRejection`, as a request's conversion refuses with `invalidArgument`.
- It maps its use case's error as an activity does (the **temporal** skill's activities): a case no retry changes returns, or throws `EventRejection` when the event itself is wrong, and every other case is rethrown, so the event is retried. No logging: the use case logged what happened.
- The use case is a system use case on the worker's database (its one role's, in a service with one), safe to run twice: its write is keyed by the fact it records, or by the event's `id` when the fact has no key of its own. `RecordBookBorrow` inserts the loan into `book_borrows`, keyed by its loan id, and raises the book's `borrow_count` only when the insert lands, in one transaction, so a redelivery and an out-of-order arrival count once.
- A reaction that waits, retries a remote call or spans services is a workflow the use case starts, by an id that names the event, with the policies an event's start takes (the **temporal** skill's starting a run).

`EventConsumer`, from `<Project>Events`, runs a handler over one topic. It decodes each message into the handler's event, and stores the message's offset once `receive(_:)` returns or throws `EventRejection`, logging a rejection, and a value that doesn't decode, with its topic, partition and offset. Any other error it logs and retries after a pause, before the next message, so an offset never passes an event the handler hasn't finished. Kafka commits the stored offsets, so a restart redelivers at most what was handled since the last commit.
