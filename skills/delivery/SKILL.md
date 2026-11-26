---
name: delivery
description: Ships Swift server packages. Use when setting up a package's CI/CD, a library's release, a service's container image, a deployment to Dokploy or another platform, or fixing a CI failure in a Swift server package. Builds on GitHub Actions workflows from swift-microservices/ci. Not for iOS or macOS app distribution.
---

# Delivery

## Purpose

Decides how each Swift server package is tested in CI, released, built into an image and deployed: its package kind, the gate every change passes, the CI workflows that call `swift-microservices/ci`, and the deployment contract every platform meets. Which packages and commands a backend has is the **architecture** skill's; how its code reads is the **code-style** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: `bookshelf-core`, a system library, for a library's CI workflows, and Loans, a service, for a service's image and deploys.

## Troubleshooting

- CI's `XPostgresTests` and `XValkeyTests` find no database unless the CI workflow passes `postgres_image` and `valkey_image`, which set `POSTGRES_*` and `VALKEY_*` ([tests](references/delivery.md#tests)).
- A stop timeout shorter than the worker's shutdown period cuts in-flight activities off, and they repeat their effects ([the deployment contract](references/delivery.md#the-deployment-contract)).
- On Dokploy, the deploy reads an application's containers only on the server it deploys from, so an application spread across Swarm nodes keeps a replica there ([applications](references/delivery-dokploy.md#applications)).

## Prerequisites

- `swift-microservices/ci`'s [README](https://github.com/swift-microservices/ci#readme), which gives each CI workflow's inputs and secrets.
- The sibling skills **architecture**, whose `scripts/swift_ci.sh` runs CI's build and test flags on any machine, and **code-style**, whose formatting each package's `.swift-format` follows.

## Available Scripts

None of its own: the **architecture** skill's `scripts/swift_ci.sh` reproduces CI's build and test.

## Limitations

- Setting up the platform and its servers, the edge proxy and certificate issuance are outside this skill, as the **architecture** skill's out of scope lists.
- Dokploy is the only platform with a reference; another deploys by the deployment contract alone ([delivery](references/delivery.md)).

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist |
| [delivery.md](references/delivery.md) | CI, releases, the gate or the deployment contract |
| [delivery-dokploy.md](references/delivery-dokploy.md) | Deploying to Dokploy |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response and tick each item as it's done. A line naming a sibling skill, such as **architecture**, loads it there.

| Checklist | When |
|---|---|
| [Set up CI/CD](references/checklists.md#set-up-cicd) | A package's CI, release and deploy |
