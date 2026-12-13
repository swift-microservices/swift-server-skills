---
type: regex
target: trace
pattern: '"content":"(?=(?:[^"\\\n]|\\.)*package import Temporal\\n)(?=(?:[^"\\\n]|\\.)*context: WorkflowContext<)(?:[^"\\\n]|\\.)*@Workflow\\n'
weight: 2
---

The workflow is written to swift-temporal-sdk's own API, with the import a package type needs
