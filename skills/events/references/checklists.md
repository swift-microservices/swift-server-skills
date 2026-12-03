# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Add an event

```
- [ ] An event, not a workflow or RPC (choosing a mechanism), in the plan's Events, on the plan's driver (transport.md#the-driver)
- [ ] Publisher: its contract (contract.md), outbox and relay (outbox.md)
- [ ] Each consumer: a system use case safe to run twice (the architecture skill's system use cases), its handler (consumers.md)
- [ ] Worker roots (transport.md#the-worker); tests over mocks (the testing skill)
- [ ] The delivery skill's Verify
```
