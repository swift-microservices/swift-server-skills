# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Instrument a process

```
- [ ] Bootstrap swift-otel once in the Observability section, first after configuration; its service first in the ServiceGroup, the logger created after it (The backend)
- [ ] Put the tracing interceptors and middleware at every hop, with request and response metadata off (Metrics and tracing)
- [ ] Register grpc.health.v1 in Serve, or GET /health first on the gateway's router (Health)
- [ ] Check each log line holds nothing the never-logged list names (Logging)
- [ ] The delivery skill's Verify
```
