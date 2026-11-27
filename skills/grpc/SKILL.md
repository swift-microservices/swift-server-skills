---
name: grpc
description: Builds a Swift service's gRPC contracts. Use when adding or changing an RPC, a proto contract, XService or XInternalService, a handler and its conversions, a paged list, status codes, an interceptor, a gRPC client for another service, or a gRPC transport. Builds on grpc-swift 2 and swift-protobuf, with every contract in the project's protos package. Not for gRPC clients in iOS or macOS apps. Applies even when the user only says RPC or protobuf.
---

# gRPC

## Purpose

Decides a service's gRPC surface: its contracts in the protos package, the proto services it implements, handlers and their conversions, paged lists, status codes, interceptors, the gRPC clients that implement Core's ports, and the transports. Which services exist, and which processes may call an internal RPC, are the **architecture** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: Loans' `LoanService`, Catalog's `BookInternalService`, the paged lists `ListAllLoans` by key and `ListLoans` by page number, and `GRPCCatalogClient` for Loans' `CatalogClient` port.

## Naming

| Kind | Name | Example |
|---|---|---|
| Proto package and file | `<project>.<x>.v1`; `<project>/<x>/v1/<x>.proto`, in the target `XProtos` | `bookshelf.loans.v1`, `bookshelf/loans/v1/loans.proto` |
| Proto services | `<Resource>Service` and `<Resource>InternalService`; the service's name when its RPCs aren't about one resource | `LoanService`, `BookInternalService`, `IdentityService` |
| RPCs | The standard methods' verbs (`Get`, `List`, `Create`, `Update`, `Delete`, `BatchGet` for several by id), or a domain verb and noun; an administrators' list of everyone's is `ListAll…`; an internal read whose key differs from the public RPC of the same name adds its key (`GetMemberByEmail`) | `GetBook`, `ListLoans`, `ListAllLoans`, `BorrowBook` |
| Paging | Requests carry `page_size` and `page`, or `page_token`; responses `page_info` (`page`, `page_size`, `total_count`, `total_pages`) or `next_page_token`. A client-chosen order is `order_by`, a field and an optional ` desc`. Over HTTP the same names in camelCase | `ListLoansRequest.page_size`, `ListAllLoansResponse.next_page_token` |
| gRPC service types | The proto service's name | `LoanService`, `BookInternalService` |

## Troubleshooting

- A field number reused or renumbered decodes old messages into the wrong field, with no error ([contracts](references/contracts.md#contracts-in-the-protos-package)).
- Paging added to a list later silently cuts old clients' lists short ([lists and pages](references/contracts.md#lists-and-pages)).

## Prerequisites

- The **architecture** skill, whose targets and stack this skill builds on, whose use cases its handlers hold and whose ports its clients implement; the **executable** skill, whose composition roots build its servers and clients; the **delivery** skill, whose Verify ends every change; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- The gateway's HTTP routes over these contracts are the **hummingbird** skill's.

## References

Read a reference only when the task reaches its row.

| Reference | Read when |
|---|---|
| [contracts.md](references/contracts.md) | A contract, an RPC's audience, an internal service, a paged list or a status code |
| [handlers.md](references/handlers.md) | A handler or a conversion between Protobuf and the domain |
| [transport.md](references/transport.md) | An interceptor, a gRPC client for a port, or a transport |

## Instructions

Copy the checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. The **architecture** skill's Add a service and Add an operation name this skill at their contract and XGRPC lines; a change to a contract or the gRPC layer alone, with no new use case, runs the checklist below. The `.md` files a checklist names are in `references/`.

### Change a contract

A field, a status code, a paged list, an interceptor, a client or a transport.

```
- [ ] The change in <project>-protos: new fields take new numbers, none reused or renumbered (contracts.md#contracts-in-the-protos-package)
- [ ] A list's paging and a status code as contracts.md gives them (contracts.md#lists-and-pages, contracts.md#status-codes)
- [ ] <project>-protos released and tagged; the service, the gateway and each client raise their requirement
- [ ] The handler's conversions and its switch over every error case (handlers.md)
- [ ] An interceptor, a client for a port or a transport (transport.md); an internal RPC's callers (the security skill's mutual TLS)
- [ ] Tests: the handler's statuses and the conversions, over mocks (the testing skill)
- [ ] The delivery skill's Verify
```
