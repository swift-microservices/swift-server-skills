# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Add a durable process

```
- [ ] Before designing, search online for its standard, then an implementation to adopt; invent nothing (the architecture skill's building the established way)
- [ ] Design the workflow: waiting, handlers, compensation, versioning (workflows.md#changing-a-workflow)
- [ ] Each person's change: its use case writes it and signals the run in one transaction, or sends an update if only the run decides (workflows.md#reaching-a-run)
- [ ] XCore: the system use cases its activities run, adopted by the worker scope (the architecture skill's system use cases)
- [ ] XCore/Workflows/<WorkflowName>/: the workflow, its activity container over use case and port protocols, named ActivityOptions (workflows.md, activities.md)
- [ ] The use case that starts it, holding TemporalClient and the task queue, last inside its transaction, by a deterministic id
- [ ] Executable: TemporalClient and the task queue into Serve's use cases; the worker group and its Run root (transport.md)
- [ ] Tests: the workflow and the starting use case on the test server, its activities over mocks (the testing skill)
- [ ] The delivery skill's Verify
```
