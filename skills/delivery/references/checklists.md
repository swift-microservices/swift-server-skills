# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Verify

```
- [ ] scripts/swift_ci.sh build and test, with --library for a library and POSTGRES_* and VALKEY_* set for a service (Tests)
- [ ] The architecture skill's check_boundaries.sh from a service's, the gateway's or a monolith's root, and the code-style skill's Verify
- [ ] Confirm each skill the task's checklist names was loaded, or report one that couldn't be
- [ ] Fix each failure at its cause and repeat until all pass
- [ ] Leave unticked each check or test suite that couldn't run here, such as one missing a toolchain, Postgres or swift-format, and say why
```

## Set up CI/CD

```
- [ ] The package's kind: public library, system library or service (Package kinds)
- [ ] Its CI on the plan's CI host (The gate): on GitHub, swift-microservices/ci's CI workflows as its README gives them, each pinned to a release's commit
- [ ] .swift-format (the code-style skill's formatting), and the license header files Soundness checks
- [ ] A service: its image and its platform's deploy (The deployment contract)
- [ ] Each release's checks, and its rollback to the previous image (The deployment contract)
- [ ] Verify
```

## Prepare for production

```
- [ ] Each role's pool, within Postgres's max_connections (the persistence skill's connections)
- [ ] Each root: observability (the observability skill), secrets from files (the security skill), the worker's shutdown period (the temporal skill's worker)
- [ ] The plan's Operations, answered by the user (the architecture skill's plan)
- [ ] Verify
```
