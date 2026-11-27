---
name: grpc
description: Builds a Swift service's gRPC contracts. Use when adding or changing an RPC, a proto contract, XService or XInternalService, a handler and its conversions, a paged list, status codes, an interceptor, a gRPC client for another service, or a gRPC transport. Builds on grpc-swift 2 and swift-protobuf, with every contract in the project's protos package. Not for gRPC clients in iOS or macOS apps. Applies even when the user only says RPC or protobuf.
---

# gRPC

## Purpose

Decides a service's gRPC surface: its contracts in the protos package, the proto services it implements, handlers and their conversions, paged lists, status codes, interceptors, the gRPC clients that implement Core's ports, and the transports. Which services exist, and which processes may call an internal RPC, are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `LoanService`, Catalog's `BookInternalService`, the paged lists `ListAllLoans` by key and `ListLoans` by page number, and `GRPCCatalogClient` for Loans' `CatalogClient` port.

## Troubleshooting

- A field number reused or renumbered decodes old messages into the wrong field, with no error ([contracts](references/contracts.md#contracts-in-the-protos-package)).
- Paging added to a list later silently cuts old clients' lists short ([lists and pages](references/contracts.md#lists-and-pages)).

## Prerequisites

- The **architecture** skill, whose shapes, composition roots, stack and Verify this skill builds on, and the **code-style** skill, which every Swift file follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/swift_ci.sh` and `scripts/check_boundaries.sh` check what this skill's code must pass.

## Limitations

- The gateway's HTTP routes over these contracts are the **hummingbird** skill's.

## References

Read a reference only when the task reaches its row.

| Reference | Read when |
|---|---|
| [contracts.md](references/contracts.md) | A contract, an RPC's audience, an internal service, a paged list or a status code |
| [handlers.md](references/handlers.md) | A handler or a conversion between Protobuf and the domain |
| [transports.md](references/transports.md) | An interceptor, a gRPC client for a port, or a transport |

## Instructions

This skill has no checklist of its own. The **architecture** skill's Add a service and Add an operation name it at their contract and XGRPC lines: read the reference the line reaches there, and finish with the **architecture** skill's Verify.
