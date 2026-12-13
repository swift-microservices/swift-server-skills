---
type: regex
target: trace
pattern: '@Workflow\\n(?:[^"\\\n]|\\.)*Delete\w*Loans\w*\.self(?:[^"\\\n]|\\.)*Delete(?:User|Account|Member)\w*\.self'
weight: 1
---

The workflow deletes the loans before the user
