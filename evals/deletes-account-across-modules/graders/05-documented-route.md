---
type: regex
target: { source: file, path: bookshelf-server/Sources/Gateway/openapi.yaml }
pattern: '/account:[\s\S]*?\bdelete:'
weight: 1
---

openapi.yaml has DELETE /account
