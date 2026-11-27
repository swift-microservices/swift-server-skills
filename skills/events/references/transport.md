# Transport

How a service's processes reach Kafka: the brokers, TLS against the environment's authority, and the service's own Kafka user, as `<Project>Events`' readers set them. The authority and what each hop proves are the **security** skill's.

- `<Project>Events`' readers give every client what the project fixes: the brokers, TLS and its service's Kafka user (the **security** skill's trust model); a producer idempotence and acknowledgment by every in-sync replica; a consumer its group, `<x>`, offsets stored only by `EventConsumer`, and the oldest offset for a group that has none, so a new consumer reads the topic from its start. A topic's name is a configuration key the publisher's and each consumer's defaults set alike.
- Each service with events has its own Kafka user, named for it, whose ACLs write only its own topics and read only the topics, in its own group, that the plan lists for it. A password proves it rather than the process's certificate: swift-kafka-client loads a certificate once, so a renewed one would reach it only on a restart.
