---
type: regex
arm: with-only
target: trace
pattern: '("file_path"\s*:\s*"[^"]*architecture/references|\b(cat|sed|head)\b[^\n"]*)/use-cases\.md'
---

Reads the architecture skill's use-cases reference before writing the use case, with the Read tool or a shell command
