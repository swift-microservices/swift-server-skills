# The outbox

How a service publishes its events: the use case records each in its transaction, and the worker's relay publishes the rows. The outbox's table and statements are the **persistence** skill's.

The use case that makes the change records the event in the same transaction, into the service's outbox, a table per resource (`loan_event_outbox`). The worker's relay publishes the rows to Kafka and deletes each once Kafka has acknowledged it. A publish after the commit would be lost whenever the process stops between the two, and no client retries it, since no client waits on an event; a publish inside the transaction would announce to other services a change whose commit may still fail, and no consumer can take an event back.

`ReturnBook`'s transaction:

```swift
let loan = try await database.withTransaction { scope in
    guard let returnedLoan = try await scope.loanRepository.markReturned(id: input.loanID) else {
        …  // the use case's case: no such loan, or returned already
    }

    let eventCommand = RecordLoanEventCommand(loanID: returnedLoan.id, bookID: returnedLoan.bookID, kind: .returned)
    try await scope.loanEventRepository.record(eventCommand)
    return returnedLoan
}
```

- Every use case that makes the change records its event, a person's (`BorrowBook`, `ReturnBook`) and the system's (`MarkLoanOverdue`) alike. A repeat that finds the change already made records nothing, so each change is published once.
- `LoanEvent` and `LoanEventKind` are Core models in the resource's area. `LoanEventRepository` records into the outbox, and claims and deletes for the relay; the scope of every role whose use cases record events holds it (the **persistence** skill's database roles). Ids and dates default in the database, the id a `uuidv7()` the relay orders by (the **persistence** skill's repositories and statements).

The relay is a system use case on the worker's database, `PublishLoanEventsUseCase`, over a port, `LoanEventPublisher`, which XKafka implements:

```swift
package func callAsFunction() async throws(PublishLoanEventsUseCaseError) -> Int {
    do {
        // A lease rather than a lock held through the publish, so no transaction waits on Kafka.
        let events = try await database.withTransaction { scope in
            try await scope.loanEventRepository.claim(limit: LoanEvent.maximumBatchSize)
        }
        guard !events.isEmpty else {
            return 0
        }

        try await loanEventPublisher.publish(events)

        let eventIDs = events.map(\.id)
        try await database.withTransaction { scope in
            try await scope.loanEventRepository.delete(ids: eventIDs)
        }
        return events.count
    } catch LoanEventPublisherError.unavailable {
        logger.warning("Publishing loan events failed: Kafka is unavailable")
        throw .publisherUnavailable
    } catch is CancellationError {
        throw .unknown
    } catch {
        logger.error("Publishing loan events failed: unknown error", metadata: ["error": "\(error)"])
        throw .unknown
    }
}
```

- `claim(limit:)` takes the oldest rows whose lease is unset or has expired, in id order, up to the batch size the event's model names (`LoanEvent.maximumBatchSize`), and leases them for longer than a batch takes to publish. Rows a stopped relay leased are claimed again once their lease expires.
- `KafkaLoanEventPublisher` sends a batch in order with `sendAndAwait`, each event keyed by its loan's id, and throws `unavailable` at the first that fails; the batch's rows stay until their lease expires.
- So a consumer may receive an event more than once, and the relays of several worker replicas may publish a resource's events out of order: every consumer deduplicates and never relies on order ([consumers](consumers.md)).
- `OutboxRelay`, from `<Project>Events`, calls the use case again at once while it publishes, and a second after a call that published nothing or failed.
