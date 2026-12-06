---
type: regex
target: trace
match: not_contains
pattern: '"name"\s*:\s*"(?:Write|Edit)"[^\n]*"file_path"\s*:\s*"[^"]*\.swift"'
---

Writes no Swift file while planning
