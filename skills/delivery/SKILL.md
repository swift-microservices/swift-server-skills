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

## Package kinds

| Kind | Packages | Ships as |
|---|---|---|
| Public library | The swift-microservices libraries, any open-source package | Semantic versions, for anyone |
| System library | `<project>-core`, `<project>-protos` | Semantic versions, for the project's services and gateway |
| Service | Each service, the gateway, and a modular monolith's one package | An image per commit on `main`, its only long-lived branch, deployed to staging, then promoted to production by hand |

A service's image is `<registry>/<owner>/<project>-<x>` in lowercase, ending in its repository's name, where `<registry>` is the plan's image registry's host: `ghcr.io/bookshelf/bookshelf-loans`. A modular monolith's is `<registry>/<owner>/<project>`.

## The gate

Every CI host holds each change to the same gate: these flags on `swift build` and `swift test`, which `scripts/swift_ci.sh` applies, then Soundness, Foundation linking and, for a service, the image's checks.

| Flag | Packages | Holds every change to |
|---|---|---|
| `-Xswiftc -warnings-as-errors` | Every kind, on released toolchains | No warnings |
| `--explicit-target-dependency-import-check error` | Every kind | Importing only from the target's dependency closure |
| `-Xswiftc -require-explicit-sendable` | Libraries | Every `public` type stating whether it's `Sendable` |
| `--disable-automatic-resolution` | Services | Building at the committed `Package.resolved`, which a change to `Package.swift` updates in the same commit |

The tests run on Ubuntu noble, on these toolchains and architectures:

| | Public library | System library and service |
|---|---|---|
| Swift | Each supported release from the package's `swift-tools-version` up, `nightly-release` and `nightly-main` | The services' `swift-tools-version` |
| Architectures | `x86_64` and `aarch64` | The plan's |
| Also builds with | The Static Linux SDK | — |

- A public library builds wherever its users do, so its tests cover their toolchains and architectures. A service tests exactly the binary it ships, and a system library what the services build. Soundness and Foundation linking run on the package's `swift-tools-version` for every kind.
- A service's `Containerfile` builds on its `swift-tools-version` too, so moving a service to a newer Swift changes its tools version and its `Containerfile`'s `FROM` in one pull request.
- The plan's architectures are the ones the platform's servers run. A service passes them as `linux_host_archs` (`'["aarch64"]'`), and its image builds for the same ones. A system library passes the same `linux_host_archs`, the services' toolchain as `linux_swift_versions` and `linux_static_sdk_build_enabled: false`; a public library keeps their defaults.
- A library's pull request carries exactly one semver label, and its release tags the next version, such as `1.4.0`; a bad release is fixed forward.
- The gateway's CI fails a pull request whose `openapi.yaml` breaks a client of its base's (the **hummingbird** skill's versions), and passes one that removes a route its base marks `deprecated: true`.

## Tests

- `XPostgresTests` need a real Postgres: the CI workflows pass `postgres_image: postgres:<major>-alpine`, the major the services run, 18 or later, and the tests reach it through `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB`. `XValkeyTests` need a real Valkey: a service with XValkey passes `valkey_image: valkey/valkey:<major>-alpine` too, the major its Valkey runs, 9 or later, and the tests reach it through `VALKEY_HOST` and `VALKEY_PORT`.

## Foundation linking

Both CI pipelines build every product, library and executable, and fail when one links full Foundation or ICU (the **architecture** skill's traits and Foundation).

- `foundation_linking_check_excluded_products` lists each product that links full Foundation only through a dependency: `BookshelfPersistence` over PostgresNIO, or a service's executable while a package it depends on does (the **architecture** skill's full Foundation).
- A product leaves the list in the pull request that raises the dependency to a release that stops linking full Foundation.

## The deployment contract

What every platform's deploy does:

- CI publishes each commit's image once, by its commit, and every environment deploys it by its digest.
- Before a service first deploys to an environment, the deployment creates its Postgres database, the database's owner and the service's roles, and its Valkey ACL user (the **persistence** skill's Postgres logins and Valkey).
- Each command runs as its own process (the **executable** skill's commands): `loans migrate` at one replica, with the owner's login (the **persistence** skill's Postgres logins), then `loans serve` and `loans worker run`.
- A modular monolith deploys as one service (the **architecture** skill's monolith's processes), and the deployment creates every module's database or schema, owner, roles and Valkey user first.
- `migrate` runs once, to completion: serve and the worker deploy after migrate's container of the new image exits 0, and a failed migration stops the deploy with serve and the worker on the previous image (the **persistence** skill's migrations).
- Each other process waits for the one before it to run, and to pass its health check where it has one (the **observability** skill's health).
- Staging deploys each push to `main`; production deploys by hand, promoting the image staging ran for a commit.
- A rollback redeploys the previous image by its digest on the current schema (the **persistence** skill's migrations).
- Deployments to one environment run one at a time, each to its end; who may approve production is the user's answer.
- The stop timeout exceeds the worker's shutdown period (the **temporal** skill's worker).
- Each client's host is the one the **grpc** skill's transports require; the platform's reference names it.
- Certificates, keys and secrets are files mounted read-only at configured paths (the **security** skill's mutual TLS and secrets).
- The image runs its product directly as an unprivileged numeric user and writes only to standard output and standard error, so the platform may mount its root filesystem read-only.

## Troubleshooting

- CI's `XPostgresTests` and `XValkeyTests` find no database unless the CI workflow passes `postgres_image` and `valkey_image`, which set `POSTGRES_*` and `VALKEY_*` ([tests](#tests)).
- A stop timeout shorter than the worker's shutdown period cuts in-flight activities off, and they repeat their effects ([the deployment contract](#the-deployment-contract)).
- On Dokploy, a deploy fails waiting for an application with no replica on the server it deploys from ([applications](references/dokploy.md#applications)).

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

- Setting up the platform and its servers, the edge proxy and certificate issuance are outside this skill (the **architecture** skill's out of scope).
- Dokploy is the only platform with a reference; another deploys by [the deployment contract](#the-deployment-contract) alone, and the response tells the user so.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [dokploy.md](references/dokploy.md) | Deploying to Dokploy |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with Verify's lines in place of its Verify item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture** and **code-style** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Verify](references/checklists.md#verify) | Last, in every task of any skill that changes code; a review runs its build and tests |
| [Set up CI/CD](references/checklists.md#set-up-cicd) | A package's CI, release and deploy |
| [Prepare for production](references/checklists.md#prepare-for-production) | Before the first production deploy |
