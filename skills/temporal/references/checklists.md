# Checklists

Each task's checklist, which the agent copies into its response as [the instructions](../SKILL.md#instructions) give. The `.md` files a checklist names are references beside this one.

## Add a durable process

```
- [ ] When the feature has a standard or an open choice, search online (the code-style skill's building the established way), then design it
- [ ] Design the workflow: waiting, handlers, compensation, versioning (workflows.md#changing-a-workflow)
- [ ] Each person's change: its use case writes it, then signals the run, or sends an update if only the run decides (workflows.md#reaching-a-run-from-a-use-case)
- [ ] XCore: the system use cases its activities run, adopted by the worker scope (the architecture skill's system use cases)
- [ ] XCore/Workflows/<WorkflowName>/: the workflow, its activity container over use case and port protocols, named ActivityOptions (workflows.md)
- [ ] The use case that starts it, holding TemporalClient and the task queue, after its transaction commits, by a deterministic id
- [ ] Executable: TemporalClient and the task queue into Serve's use cases; the worker group and its Run root
- [ ] Tests: the workflow and the starting use case on the test server, its activities over mocks
- [ ] The architecture skill's Verify
```
