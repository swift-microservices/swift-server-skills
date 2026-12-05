# Transport

How a service's events travel: the driver behind swift-events, the worker that runs the relay and the subscribers, and how each driver's client connects. The authority and what each hop proves are the **security** skill's.

## Contents
- The driver
- The worker
- Kafka
- Valkey
- In process

## The driver

Which broker carries a system's events is the plan's answer, with no default: Kafka, through swift-events-kafka, or Valkey, through swift-events-valkey. A system has one, since a publisher and its consumers meet on it.

| | Kafka | Valkey |
|---|---|---|
| Fits | A system whose consumers must scale out, or keep every acknowledged event through a failover | A system already on Valkey, with one worker replica per service |
| Orders | A key's events | A topic's events |
| A handler that keeps throwing holds | Its partition | Its topic |
| A consumer group | Spreads over the topic's partitions | Is one subscriber |
| An acknowledged event | Is held by every in-sync replica | Is in the primary's memory, so a failover can lose it |

What else each promises is its own documentation: [swift-events-kafka](https://github.com/swift-microservices/swift-events-kafka), [swift-events-valkey](https://github.com/swift-microservices/swift-events-valkey).

- Core links [swift-events](https://github.com/swift-microservices/swift-events)' `Events` and no driver: a use case holds `any EventPublisher`, and a handler is an `EventHandler`. Neither names a broker.
- Only the worker's root links the driver, `EventsKafka` or `EventsValkey`, and builds a publisher and a subscriber per topic over the client it runs.
- A topic's name is a configuration key (`events.topics.loanEvents`) the publisher's and each consumer's defaults set alike.
- A modular monolith whose every consumer is one of its modules takes neither ([in process](#in-process)).

## The worker

A service's events run in its worker process (the **executable** skill's commands): the relay when it publishes, and a subscriber per topic it consumes. Catalog has no workflows, so its worker builds no Temporal worker. On Kafka, Loans' worker root adds:

```swift
// MARK: - Events
let loanEventsTopic = try config.requiredString(forKey: "events.topics.loanEvents")
let kafkaConfig = config.scoped(to: "kafka")
let producerConfig = try KafkaProducerConfig(config: kafkaConfig)
let (kafkaProducer, _) = try KafkaProducer.makeProducer(config: producerConfig)
let loanEventPublisher = KafkaEventPublisher(producer: kafkaProducer, topic: loanEventsTopic)
let publishLoanEventsUseCase = PublishLoanEventsUseCase(
    database: workerDatabase,
    loanEventPublisher: loanEventPublisher,
    logger: logger
)
let loanEventRelay = OutboxRelay(logger: logger) {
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
let loanEventHandler = LoanEventHandler(recordBookBorrowUseCase: recordBookBorrowUseCase, logger: logger)
let loanEventSubscriber = KafkaEventSubscriber(
    consumer: loanEventConsumer,
    messages: loanEventMessages,
    handler: loanEventHandler,
    logger: logger
)
```

- One client serves every topic a process publishes, and a publisher per topic borrows it. On Kafka each subscriber takes a `KafkaConsumer` of its own.
- A client comes before what borrows it, and after the database clients: a producer before its relays, a `KafkaConsumer` before its subscriber. So a relay stops before its producer flushes, and a handler finishes its event before its consumer leaves the group (the **executable** skill's ServiceGroup).
- `OutboxRelay` and the subscribers are `Service`s, and the worker serves nothing for them.

## Kafka

- `<Project>Events`' readers give every client what the project fixes: the brokers, TLS and its service's Kafka user (the **security** skill's trust model); a producer idempotence and acknowledgment by every in-sync replica; a consumer its group, `<x>`, offsets stored only by its subscriber (`enableAutoOffsetStore` off), and the oldest offset for a group that has none, so a new consumer reads the topic from its start.
- Each service with events has its own Kafka user, named for it, whose ACLs write only its own topics and read only the topics, in its own group, that the plan lists for it. A password proves it rather than the process's certificate: swift-kafka-client loads a certificate once, so a renewed one would reach it only on a restart.
- The deployment creates each topic with the partitions and retention the plan records; nothing relies on the broker creating one.
- swift-kafka-client's `consumer.lag` metric shows whether a consumer keeps up.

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

- A group is one subscriber, so the worker of a service that consumes runs as one replica, stopped before its replacement starts; in a modular monolith, that is the whole `worker run`. A worker that must scale out is a reason to choose Kafka.
- `retention` is the plan's for the topic, read from `events.retention.loanEventsSeconds`. Entries older than it are trimmed whether or not every group has read them, so it exceeds the longest a consumer may stay down.
- A service's ACL user also reaches the streams of the topics the plan lists for it, its own and the ones it consumes, beside its own keys.
- The instance that carries events keeps them until they're read, unlike the short-lived values beside them: its eviction policy, persistence and replication are the deployment's, set as the driver's documentation gives them.
- A subscriber holds one pooled connection while it waits, and logs a Valkey fault and reads again, so a fault that doesn't pass shows as a repeating error line.

## In process

A modular monolith whose every publisher and consumer is one of its modules needs no broker: swift-events' `InProcessEventPublisher` hands a topic's events to the handlers subscribed to it, on the relay's own task, and returns once each has handled them. The worker's root builds one per topic, in place of a driver's publisher and subscribers:

```swift
// MARK: - Events
let loanEventPublisher = InProcessEventPublisher()
let loanEventHandler = LoanEventHandler(recordBookBorrowUseCase: recordBookBorrowUseCase, logger: logger)
loanEventPublisher.subscribe(loanEventHandler)
let publishLoanEventsUseCase = PublishLoanEventsUseCase(
    database: loansWorkerDatabase,
    loanEventPublisher: loanEventPublisher,
    logger: logger
)
let loanEventRelay = OutboxRelay(logger: logger) {
    try await publishLoanEventsUseCase()
}
```

- The root subscribes every handler of a topic before it builds the topic's relay, since a batch published with no handler subscribed is dropped, and its events leave the outbox unhandled.
- A handler's throw fails the batch, which stays in the outbox for the relay's next pass, so the handlers before it see the event again, as any consumer may ([consumers](consumers.md)).
- Nothing waits in memory: an event is in its publisher's outbox until every handler has returned, and the relay's lease lets every replica of the worker run it.
- The publisher's module names no consumer: only the root knows which handlers a topic has. An event's contract, its outbox and its handlers are a service's, and no topic is created or configured.
- A consumer outside the process, such as another backend or a warehouse, calls for a broker, and the backend then takes [the driver](#the-driver) for every topic.

