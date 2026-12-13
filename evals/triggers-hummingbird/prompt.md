---
tags: [trigger]
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Agent]
---

add GET /v1/loans/{id} to bookshelf-server, 404 if it isn't theirs. the use case already exists, just wire the endpoint
