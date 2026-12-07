# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Instrument a process

```
- [ ] Bootstrap swift-otel once in the Observability section, first after configuration, each signal's protocol gRPC; its service first in the ServiceGroup, the logger created after it (The backend)
- [ ] Bind the root's logger with withLogger(logger) around the group's run, and pass it to each library initializer that takes one (Logging)
- [ ] Put the tracing interceptors and middleware at every hop, with request and response metadata off (Metrics and tracing)
- [ ] On the gateway, register GET /health first on the router (Health)
- [ ] Check each log line holds nothing the never-logged list names (Logging)
- [ ] The delivery skill's Verify
```
