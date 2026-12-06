# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Verify

```
- [ ] scripts/swift_ci.sh build and test, with --library for a library and POSTGRES_* and VALKEY_* set for a service (SKILL.md#tests); report any suite that can't run
- [ ] The architecture skill's check_boundaries.sh from a service's, the gateway's or a monolith's root, and the code-style skill's Verify
- [ ] Each skill the task's checklist names was loaded, whatever the package's size, or reported as one that couldn't be loaded
- [ ] Fix and repeat until all pass; a concurrency diagnostic is never silenced
- [ ] A check that couldn't run here, such as a missing toolchain, Postgres or swift-format, stays unticked, and the response says why
```

## Set up CI/CD

```
- [ ] The package's kind: public library, system library or service (SKILL.md#package-kinds)
- [ ] Its CI on the plan's CI host, holding every change to the gate (SKILL.md#the-gate): on GitHub, swift-microservices/ci's CI workflows as its README gives them, each pinned to a release's commit
- [ ] .swift-format (the code-style skill's formatting), and the license header files Soundness checks
- [ ] A service: its image and its platform's deploy, meeting the deployment contract (SKILL.md#the-deployment-contract)
- [ ] Each release's checks, and its rollback to the previous image (SKILL.md#the-deployment-contract)
- [ ] Verify
```

## Prepare for production

```
- [ ] Each role's pool and timeouts, within Postgres's max_connections (the persistence skill's connections and timeouts)
- [ ] Each root: health and observability (the observability skill), secrets from files (the security skill), the worker's shutdown period (the temporal skill's worker)
- [ ] The plan's Operations, answered by the user (the architecture skill's plan)
- [ ] Verify
```
