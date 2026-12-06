# Microservices

What only microservices have: a package, a repository and processes per service, gRPC over mutual TLS between them, the shared packages released apart, and where each service's data lives. What a service is, and every rule on it, holds for both architectures (`SKILL.md`, [system.md](system.md)); a modular monolith's counterpart is [monolith.md](monolith.md).

## The shape

```
Clients ── HTTPS ──► edge (TLS ends) ── HTTP ──► Gateway (Hummingbird, OpenAPI)
Gateway ── gRPC, mTLS, the caller's JWT ──► each service's XService
Service, worker ── gRPC, mTLS ──► another service's XInternalService
Service, worker ──► Temporal, and its own Postgres, as the plan's answers set
Worker ── TLS ──► the events' driver, Kafka or Valkey
```

- Each service runs its own `serve` and, with workflows or events, its own worker, each scaled by its replicas (the **executable** skill's commands).
- What each hop between processes proves: the **security** skill's trust model.

## The packages

| Package | Holds |
|---|---|
| `bookshelf-identity`, `bookshelf-catalog`, `bookshelf-loans` | A service each: its targets and its executable, `identity`, `catalog`, `loans` |
| `bookshelf-gateway` | `GatewayHTTP` and its executable, `Gateway` ([the gateway package](packages.md#the-gateway-package)) |
| `bookshelf-core` | The shared targets as products ([the project's core package](packages.md#the-projects-core-package)) |
| `bookshelf-protos` | A target per contract ([the contracts package](packages.md#the-contracts-package)) |

- Every package is a repository of its own, so none holds the whole system, and the plan has a repository of its own too ([the plan](system.md#the-plan)).
- `<project>-core` and `<project>-protos` release with semantic versions, apart from each other, so contracts change without a release of `<project>-core`. Services depend on a release, never a branch or `.package(path:)`. A change to either is released and tagged first; each service and the gateway then raise their requirement.
- Before the shared packages have a remote, each is a local repository with its releases tagged, and a dependent names it by its `file://` URL and the same `from:`, which resolves as a release does; the URL becomes the remote's in one change once it exists.

## Data placement

- A service that stores data has its own Postgres instance, holding its database (`bookshelf_loans`). A service that stores nothing has none, and one whose state is all short-lived has Valkey alone.
- A plan may instead put every service's database on one instance per environment, recorded under Decisions. Databases, roles and policies stay as they are, since each role's name carries its service's name (the **persistence** skill's naming); each database admits only its own roles (the **persistence** skill's Postgres logins), and every service's pools together stay within that instance's connections.
