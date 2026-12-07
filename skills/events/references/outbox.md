# The outbox

How a service publishes its events. The outbox's table and statements are the **persistence** skill's.

The use case that makes the change records the event in the same transaction, into the service's outbox, a table per resource (`loan_event_outbox`). The worker's relay publishes the rows through swift-events' `EventPublisher` and deletes each once its publisher has taken it.

`ReturnBook`'s transaction:

```swift
let loan = try await database.withTransaction { scope in
    guard let returnedLoan = try await scope.loanRepository.markReturned(id: input.loanID) else {
        …  // the use case's case: no such loan, or returned already
    }

    let eventCommand = RecordLoanEventCommand(
        loanID: returnedLoan.id,
        bookID: returnedLoan.bookID,
        kind: .returned
    )
    try await scope.loanEventRepository.record(eventCommand)
    return returnedLoan
}
```

- Every use case that makes the change records its event, a person's (`BorrowBook`, `ReturnBook`) and the system's (`MarkLoanOverdue`) alike, and only when its change lands, so each change is published once.
- `LoanEvent` and `LoanEventKind` are Core models in the resource's area. `LoanEventRepository` records into the outbox, and claims and deletes for the relay; the scope of every role whose use cases record events holds it (the **persistence** skill's database roles). Ids and dates default in the database, the id a `uuidv7()` the relay orders by (the **persistence** skill's repositories and statements).

The relay is a system use case on the worker's database, `PublishLoanEventsUseCase`. It holds `any EventPublisher`, as it holds its database:

```swift
package func callAsFunction() async throws(PublishLoanEventsUseCaseError) -> Int {
    do {
        // Leases the batch, so each transaction ends before the publish.
        let loanEvents = try await database.withTransaction { scope in
            try await scope.loanEventRepository.claim(limit: LoanEvent.maximumBatchSize)
        }
        guard !loanEvents.isEmpty else {
            return 0
        }

        let events = try loanEvents.map { loanEvent in
            try Event(loanEvent)
        }
        try await loanEventPublisher.publish(events)

        let loanEventIDs = loanEvents.map(\.id)
        try await database.withTransaction { scope in
            try await scope.loanEventRepository.delete(ids: loanEventIDs)
        }
        return loanEvents.count
    } catch is CancellationError {
        throw .unknown
    } catch {
        Logger.current.error("Publishing loan events failed: unknown error", metadata: ["error": "\(error)"])
        throw .unknown
    }
}
```

- `claim(limit:)` takes the oldest rows whose lease is unset or has expired, in id order, up to the batch size the event's model names (`LoanEvent.maximumBatchSize`), and leases them for longer than a batch takes to publish.
- `publish(_:)` returns once every event is taken. On any error the rows stay until their lease expires, and the whole batch is published again.
- So an event arrives more than once and, with several worker replicas, out of order, which every consumer handles ([consumers](consumers.md)).
- `OutboxRelay`, from `<Project>Events`, calls the use case again at once while it publishes, and a second after a call that published nothing or failed.

An event's encoding is a conversion (the **grpc** skill's conversions) in Core's `Events/`, beside its `Protobuf/` (the **architecture** skill's hard rules). `Events/Event+LoanEvent.swift`:

```swift
package import Events
import LoansProtos
import SwiftProtobuf

extension Event {
    /// A loan event as its topic carries it, keyed by its loan.
    package init(_ loanEvent: LoanEvent) throws {
        let message = Bookshelf_Loans_V1_LoanEvent(loanEvent)
        let key = Array(message.loanID.utf8)
        let value: [UInt8] = try message.serializedBytes()
        self.init(key: key, value: value)
    }
}
```
