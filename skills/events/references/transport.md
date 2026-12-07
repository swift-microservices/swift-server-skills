# Transport

How a service's events travel: the driver behind swift-events, the worker that runs the relay and the subscribers, and how each driver's client connects. The authority and what each hop proves are the **security** skill's.

## Contents
- The driver
- The worker
- Kafka
- Valkey
- In process

## The driver

Which broker carries a system's events is the user's answer in the plan: Kafka, through swift-events-kafka, or Valkey, through swift-events-valkey. A system has one, since a publisher and its consumers meet on it.

| | Kafka | Valkey |
|---|---|---|
| Fits | A system whose consumers must scale out, or keep every acknowledged event through a failover | A system already on Valkey, with one worker replica per service |
| Orders | A key's events | A topic's events |
| A handler that keeps throwing holds | Its partition | Its topic |
| A consumer group | Spreads over the topic's partitions | Is one subscriber |
| An acknowledged event | Is held by every in-sync replica | Is in the primary's memory, so a failover can lose it |

- Core links [swift-events](https://github.com/swift-microservices/swift-events)' `Events`: a use case holds `any EventPublisher`, and a handler is an `EventHandler`.
- The worker's root alone links the driver, `EventsKafka` or `EventsValkey`, and builds a publisher and a subscriber per topic over the client it runs.
- A topic's name is a configuration key (`events.topics.loanEvents`) the publisher's and each consumer's defaults set alike.
- A modular monolith whose every consumer is one of its modules publishes in process ([in process](#in-process)).

## The worker

A service's events run in its worker process (the **executable** skill's commands): the relay when it publishes, and a subscriber per topic it consumes. On Kafka, Loans' worker root adds:

```swift
// MARK: - Events
let loanEventsTopic = try config.requiredString(forKey: "events.topics.loanEvents")
let kafkaConfig = config.scoped(to: "kafka")
let producerConfig = try KafkaProducerConfig(config: kafkaConfig)
let (kafkaProducer, _) = try KafkaProducer.makeProducer(config: producerConfig)
let loanEventPublisher = KafkaEventPublisher(producer: kafkaProducer, topic: loanEventsTopic)
let publishLoanEventsUseCase = PublishLoanEventsUseCase(
    database: workerDatabase,
    loanEventPublisher: loanEventPublisher
)
let loanEventRelay = OutboxRelay {
    try await publishLoanEventsUseCase()
}

// MARK: - Lifecycle
// observability, certificateReloader, workerPostgresClient, identityGRPCClient, catalogGRPCClient,
// kafkaProducer, loanEventRelay, worker
```

Catalog's builds a subscriber for the same topic:

```swift
let consumerConfig = try KafkaConsumerConfig(config: kafkaConfig, topic: loanEventsTopic)
let (loanEventConsumer, loanEventMessages, _) = try KafkaConsumer.makeConsumer(config: consumerConfig)
let loanEventHandler = LoanEventHandler(recordBookBorrowUseCase: recordBookBorrowUseCase)
let loanEventSubscriber = KafkaEventSubscriber(
    consumer: loanEventConsumer,
    messages: loanEventMessages,
    handler: loanEventHandler,
    logger: logger
)
```

- One client serves every topic a process publishes, and a publisher per topic borrows it. On Kafka each subscriber takes a `KafkaConsumer` of its own.
- In the group, a client comes after the database clients and before what borrows it: a producer before its relays, a `KafkaConsumer` before its subscriber. So a relay stops before its producer flushes, and a handler finishes its event before its consumer leaves the group (the **executable** skill's ServiceGroup).

## Kafka

- `<Project>Events`' readers set what the project fixes: on every client the brokers, TLS and its service's Kafka user (the **security** skill's trust model); on a producer idempotence and acknowledgment by every in-sync replica; on a consumer its group, `<x>`, offsets stored by its subscriber alone (`enableAutoOffsetStore` off), and the oldest offset for a new group, so a new consumer reads the topic from its start.
- Each service with events has its own Kafka user, named for it, whose ACLs grant only writing its own topics and reading, in its own group, the topics the plan lists for it. A password proves it, since swift-kafka-client reads a certificate only at startup and misses its renewal.
- The deployment creates each topic with the partitions and retention the plan records.

## Valkey

The driver borrows the worker's one `ValkeyClient`, built as the **persistence** skill's transport gives it. A topic is a stream whose key is the topic's name:

```swift
let loanEventPublisher = ValkeyEventPublisher(
    client: valkeyClient,
    topic: loanEventsTopic,
    retention: loanEventsRetention
)
```

```swift
let loanEventSubscriber = ValkeyEventSubscriber(
    client: valkeyClient,
    topic: loanEventsTopic,
    group: "catalog",
    handler: loanEventHandler,
    logger: logger
)
```

- A group is one subscriber, so the worker of a service that consumes runs as one replica, stopped before its replacement starts; in a modular monolith, that is the whole `worker run`. A worker that must scale out runs on Kafka.
- `retention`, the plan's for the topic, is read from `events.retention.loanEventsSeconds` and exceeds the longest a consumer may stay down, since older entries are trimmed whether every group has read them or not.
- A service's ACL user also reaches the streams of the topics the plan lists for it, its own and the ones it consumes, beside its own keys.
- The deployment sets the instance that carries events to keep them, with the eviction policy, persistence and replication [swift-events-valkey](https://github.com/swift-microservices/swift-events-valkey)'s documentation gives.

## In process

A modular monolith whose every publisher and consumer is one of its modules publishes in process: swift-events' `InProcessEventPublisher` hands a topic's events to the handlers subscribed to it and returns once each has handled them. The worker's root builds one per topic:

```swift
// MARK: - Events
let loanEventPublisher = InProcessEventPublisher()
let loanEventHandler = LoanEventHandler(recordBookBorrowUseCase: recordBookBorrowUseCase)
loanEventPublisher.subscribe(loanEventHandler)
let publishLoanEventsUseCase = PublishLoanEventsUseCase(
    database: loansWorkerDatabase,
    loanEventPublisher: loanEventPublisher
)
let loanEventRelay = OutboxRelay {
    try await publishLoanEventsUseCase()
}
```

- The root subscribes every handler of a topic before it builds the topic's relay.
- A handler's throw fails the batch, which stays in the outbox for the relay's next pass, so the handlers before it see the event again, as any consumer may ([consumers](consumers.md)).
- An event stays in its publisher's outbox until every handler has returned, and the relay's lease lets every replica of the worker run it.
- The root alone knows which handlers a topic has, and a topic is its `InProcessEventPublisher` alone. An event's contract, its outbox and its handlers take a service's shapes.
- A consumer outside the process, such as another backend or a warehouse, calls for a broker, and the backend then takes [the driver](#the-driver) for every topic.

