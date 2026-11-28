# Transport

How a service's processes reach Kafka: the brokers, TLS against the environment's authority, and the service's own Kafka user, as `<Project>Events`' readers set them, and the worker that runs the relay and the consumers. The authority and what each hop proves are the **security** skill's.

## Connecting

- `<Project>Events`' readers give every client what the project fixes: the brokers, TLS and its service's Kafka user (the **security** skill's trust model); a producer idempotence and acknowledgment by every in-sync replica; a consumer its group, `<x>`, offsets stored only by `EventConsumer`, and the oldest offset for a group that has none, so a new consumer reads the topic from its start. A topic's name is a configuration key the publisher's and each consumer's defaults set alike.
- Each service with events has its own Kafka user, named for it, whose ACLs write only its own topics and read only the topics, in its own group, that the plan lists for it. A password proves it rather than the process's certificate: swift-kafka-client loads a certificate once, so a renewed one would reach it only on a restart.

## The worker

A service's events run in its worker process (the **executable** skill's commands): the relay when it publishes, and an `EventConsumer` per topic it consumes. Catalog has no workflows, so its worker builds no Temporal worker. Loans' worker root adds:

```swift
// MARK: - Events
let kafkaConfig = config.scoped(to: "kafka")
let loanEventsTopic = try kafkaConfig.requiredString(forKey: "topics.loanEvents")
let producerConfig = try KafkaProducerConfig(config: kafkaConfig)
let (loanEventProducer, _) = try KafkaProducer.makeProducer(config: producerConfig)
let loanEventPublisher = KafkaLoanEventPublisher(producer: loanEventProducer, topic: loanEventsTopic)
let publishLoanEventsUseCase = PublishLoanEventsUseCase(
    database: workerDatabase,
    loanEventPublisher: loanEventPublisher,
    logger: logger
)
let loanEventRelay = OutboxRelay(logger: logger) {
    try await publishLoanEventsUseCase()
}

// MARK: - Lifecycle
// loggingBackend.service, observability, certificateReloader, workerPostgresClient, identityGRPCClient,
// catalogGRPCClient, loanEventProducer, loanEventRelay, worker
```

Catalog's builds a consumer for the same topic:

```swift
let consumerConfig = try KafkaConsumerConfig(config: kafkaConfig, topic: loanEventsTopic)
let (loanEventConsumer, loanEventMessages, _) = try KafkaConsumer.makeConsumer(config: consumerConfig)
let loanEventHandler = LoanEventHandler(recordBookBorrowUseCase: recordBookBorrowUseCase)
let loanEvents = EventConsumer(
    consumer: loanEventConsumer,
    messages: loanEventMessages,
    handler: loanEventHandler,
    logger: logger
)
```

- A producer comes before its relay, and a `KafkaConsumer` before its `EventConsumer`, both after the database clients they use, so the relay stops before its producer flushes, and the handler before its consumer leaves the group (the **executable** skill's ServiceGroup).
- `<Project>Events`' readers set what the project fixes for every client ([connecting](#connecting)).
- The worker serves nothing: swift-kafka-client's `consumer.lag` metric shows whether a consumer keeps up.
