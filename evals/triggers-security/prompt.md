---
tags: [trigger]
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Agent]
---

The Temporal server for bookshelf-server will need a client cert that gets renewed every 24h. How do we load it without restarting?
