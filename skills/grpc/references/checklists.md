# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it. In a modular monolith a contract is a target of the one package and releases with it, so the lines on releasing `<project>-protos` and raising a requirement are skipped, and with direct calls only events have contracts (the **architecture** skill's monolith).

## Change a contract

```
- [ ] The change in <project>-protos: new fields take new numbers, existing fields keep theirs (contracts.md#contracts-in-the-protos-package)
- [ ] A list's paging and a status code as contracts.md gives them (contracts.md#lists-and-pages, contracts.md#status-codes)
- [ ] <project>-protos released and tagged; the service, the gateway and each client raise their requirement
- [ ] The handler's conversions and its switch over every error case (handlers.md)
- [ ] An interceptor, a client for a port or a transport (transport.md)
- [ ] Tests: the handler's statuses and the conversions, over mocks (the testing skill)
- [ ] The delivery skill's Verify
```
