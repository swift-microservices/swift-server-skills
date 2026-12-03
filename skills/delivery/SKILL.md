---
name: delivery
description: Ships Swift server packages. Use when verifying a change with CI's build, test and checks, setting up a package's CI/CD, a library's release, a service's container image, a deployment to Dokploy or another platform, preparing a backend for its first production deploy, or fixing a CI failure in a Swift server package. Builds on GitHub Actions workflows from swift-microservices/ci. Not for iOS or macOS app distribution. Applies even when the user only says CI, deploy, ship or Dockerfile.
---

# Delivery

## Purpose

Decides how each Swift server package is verified, tested in CI, released, built into an image and deployed: its package kind, the gate every change passes and Verify, which runs it locally, the CI workflows that call `swift-microservices/ci`, and the deployment contract every platform meets. Which packages and commands a backend has is the **architecture** skill's; how its code reads is the **code-style** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `bookshelf-core`, a system library, for a library's CI workflows, and Loans, a service, for a service's image and deploys.

## CI workflows and platforms

On GitHub, a repository's CI workflows call `swift-microservices/ci`, whose [README](https://github.com/swift-microservices/ci#readme) gives its CI workflows, their inputs and secrets, and what each requires of a repository; read it before setting one up. A repository on another CI host runs `scripts/swift_ci.sh` and the same checks.

Where a service runs is the plan's platform (the **architecture** skill's plan). Every platform meets [the deployment contract](#the-deployment-contract), and a platform's own reference gives its deploy jobs, secrets and settings:

| Platform | Reference |
|---|---|
| Dokploy | [dokploy.md](references/dokploy.md) |

A platform without a reference here deploys by the contract alone, and the response tells the user that the skill has no reference for it.

## Package kinds

| Kind | Packages | Ships as |
|---|---|---|
| Public library | The swift-microservices libraries, any open-source package | Semantic versions, for anyone |
| System library | `<project>-core`, `<project>-protos` | Semantic versions, for the project's services and gateway |
| Service | Each service, and the gateway | An image per commit on `main`, deployed to staging, then promoted to production by hand; no versions, and no long-lived branch but `main` |

A service's image is `<registry>/<owner>/<project>-<x>`, lowercase, so it ends in its repository's exact name, where `<registry>` is the host of the plan's image registry: `ghcr.io/bookshelf/bookshelf-loans`.

## The gate

Every CI host holds each change to the same gate: these flags on `swift build` and `swift test`, which `scripts/swift_ci.sh` applies, then Soundness, Foundation linking and, for a service, the image's checks.

| Flag | Packages | Holds every change to |
|---|---|---|
| `-Xswiftc -warnings-as-errors` | Every kind, except on nightly toolchains | No warnings |
| `--explicit-target-dependency-import-check error` | Every kind | Importing no module outside the target's dependency closure |
| `-Xswiftc -require-explicit-sendable` | Libraries | Every `public` type stating whether it's `Sendable` |

The tests run on Ubuntu noble, on these toolchains and architectures:

| | Library | Service |
|---|---|---|
| Swift | Each supported release from the package's `swift-tools-version` up, `nightly-release` and `nightly-main` | The package's `swift-tools-version` |
| Architectures | `x86_64` and `aarch64`; a system library the plan's | The plan's |
| Also builds with | The Static Linux SDK | Nothing else |

- A library builds wherever its users do, on toolchains and machines it doesn't choose, so its tests cover them, such as aarch64's weaker memory ordering, which surfaces a race x86_64 hides. A service ships one binary to servers it knows, so it tests exactly what it ships. Soundness and Foundation linking run on the package's `swift-tools-version` for both.
- A service's `Containerfile` builds on its `swift-tools-version` too, so moving a service to a newer Swift changes its tools version and its `Containerfile`'s `FROM` in one pull request.
- The plan's architectures are the ones the platform's servers run. A service passes them as `linux_host_archs` (`'["aarch64"]'`, `'["x86_64"]'` or both), which `service.yml` requires, and its image builds for the same ones; with several, the commit's image is an index from which each server pulls its own. A system library passes the same `linux_host_archs`, since only the project's services build it; a public library passes none.
- A library's pull request carries exactly one semver label, and its release tags the next version without a `v`; a tag never moves, and a bad release is fixed forward.
- The gateway's CI fails a pull request whose `openapi.yaml` breaks a client of its base's (the **hummingbird** skill's versions); removing a route the base marks `deprecated: true` passes, as its sunset's pull request does.

## Tests

- `XPostgresTests` need a real Postgres: the CI workflows pass `postgres_image: postgres:<major>-alpine`, the major the services run, 18 or later, and the tests reach it through `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB`, which are unset without it. `XValkeyTests` need a real Valkey: a service with XValkey passes `valkey_image: valkey/valkey:<major>-alpine` too, the major its Valkey runs, 9 or later, and the tests reach it through `VALKEY_HOST` and `VALKEY_PORT`, unset without it.

## Foundation linking

Both CI pipelines build every product, library and executable, and fail when one links full Foundation or ICU (the **architecture** skill's traits and Foundation).

- `foundation_linking_check_excluded_products` names a product that links full Foundation only through a dependency: `BookshelfPersistence` over PostgresNIO, or a service's executable while a package it depends on does (the **architecture** skill's full Foundation). The check skips it and says so.
- A product leaves the list in the pull request that raises the dependency to a release that stops linking full Foundation.

## The deployment contract

What every platform's deploy does, whatever runs it:

- CI publishes each commit's image once, by its commit, and every environment deploys it by its digest.
- Before a service first deploys to an environment, the deployment creates its Postgres database, the database's owner and the service's roles, and its Valkey ACL user (the **persistence** skill's Postgres logins and Valkey).
- Each command runs as its own process (the **executable** skill's commands): `loans migrate` at one replica, alone holding the owner's login (the **persistence** skill's Postgres logins), then `loans serve` and `loans worker run`.
- `migrate` runs to completion: serve and the worker deploy only once migrate's container of the new image exits 0, and a failed migration stops the deploy with serve and the worker on the previous image (the **persistence** skill's migrations). Nothing restarts a migrate that exited.
- Each other process waits for the one before it to run, and to pass its health check where it has one (the **observability** skill's health).
- Staging deploys each push to `main`; production deploys by hand, promoting the image staging ran for a commit, so it runs only what staging ran.
- A rollback redeploys the previous image by its digest on the current schema; it never reverts a migration (the **persistence** skill's migrations).
- Deployments to one environment run one at a time and are never cancelled midway; who may approve production is the user's answer.
- The stop timeout exceeds the worker's shutdown period (the **temporal** skill's worker).
- Each client's host is the one the **grpc** skill's transports require; the platform's reference names it.
- Certificates, keys and secrets are files mounted read-only at configured paths (the **security** skill's mutual TLS and secrets).
- The image runs its product directly as an unprivileged numeric user and writes only to standard output and standard error, so the platform may mount its root filesystem read-only.

## Troubleshooting

- CI's `XPostgresTests` and `XValkeyTests` find no database unless the CI workflow passes `postgres_image` and `valkey_image`, which set `POSTGRES_*` and `VALKEY_*` ([tests](#tests)).
- A stop timeout shorter than the worker's shutdown period cuts in-flight activities off, and they repeat their effects ([the deployment contract](#the-deployment-contract)).
- On Dokploy, the deploy reads an application's containers only on the server it deploys from, so an application spread across Swarm nodes keeps a replica there ([applications](references/dokploy.md#applications)).

## Prerequisites

- `swift-microservices/ci`'s [README](https://github.com/swift-microservices/ci#readme), which gives each CI workflow's inputs and secrets.
- A Swift toolchain at the package's `swift-tools-version`, for `scripts/swift_ci.sh`.
- The sibling skills **architecture**, whose `scripts/check_boundaries.sh` Verify runs, and **code-style**, whose Verify it runs and whose formatting each package's `.swift-format` follows.

## Available Scripts

It's in this skill's `scripts/`, runs from the package's root and exits non-zero on failure:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/swift_ci.sh` | `swift build` or `swift test` with the flags CI applies | `[--library] <build\|test> [arguments…]` |

## Limitations

- Setting up the platform and its servers, the edge proxy and certificate issuance are outside this skill, as the **architecture** skill's out of scope lists.
- Dokploy is the only platform with a reference; another deploys by [the deployment contract](#the-deployment-contract) alone.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [dokploy.md](references/dokploy.md) | Deploying to Dokploy |

## Instructions

Copy the task's checklist below into the final response, with Verify's lines in place of its final `Verify` item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, such as **architecture**, since its rules aren't in this skill. The `.md` files a checklist names are in `references/`.

### Verify

Last, in every task of any skill that changes code; a review runs its build and tests.

```
- [ ] scripts/swift_ci.sh build and test, with --library for a library and POSTGRES_* and VALKEY_* set for a service (SKILL.md#tests); report any suite that can't run
- [ ] The architecture skill's check_boundaries.sh from a service's or the gateway's root, and the code-style skill's Verify
- [ ] Each skill the task's checklist names was loaded, or reported as skipped
- [ ] Fix and repeat until all pass; a concurrency diagnostic is never silenced
- [ ] A check that couldn't run here, such as a missing toolchain, Postgres or swift-format, stays unticked, and the response says why
```

### Set up CI/CD

A package's CI, release and deploy.

```
- [ ] The package's kind: public library, system library or service (SKILL.md#package-kinds)
- [ ] Its CI on the plan's CI host, holding every change to the gate (SKILL.md#the-gate): on GitHub, swift-microservices/ci's CI workflows as its README gives them, each pinned to a release's commit
- [ ] .swift-format (the code-style skill's formatting), and the license header files Soundness checks
- [ ] A service: its image and its platform's deploy, meeting the deployment contract (SKILL.md#the-deployment-contract)
- [ ] Each release's checks, and its rollback to the previous image (SKILL.md#the-deployment-contract)
- [ ] Verify
```

### Prepare for production

Before the first production deploy.

```
- [ ] Each role's pool and timeouts, within Postgres's max_connections (the persistence skill's connections and timeouts)
- [ ] Each root: grpc.health.v1 and observability (the observability skill), secrets from files (the security skill), the worker's shutdown period (the temporal skill's worker)
- [ ] The plan's Operations, answered by the user (the architecture skill's plan)
- [ ] Verify
```
