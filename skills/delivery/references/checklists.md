# Checklists

Each task's checklist, which the agent copies into its response as [the instructions](../SKILL.md#instructions) give. A section a checklist names is in the skill's `SKILL.md`.

## Set up CI/CD

```
- [ ] The package's kind: public library, system library or service (SKILL.md#package-kinds)
- [ ] Its CI on the plan's CI host, holding every change to the gate (SKILL.md#the-gate): on GitHub, swift-microservices/ci's CI workflows as its README gives them, each pinned to a release's commit
- [ ] .swift-format (the code-style skill's formatting), and the license header files Soundness checks
- [ ] A service: its image and its platform's deploy, meeting the deployment contract (SKILL.md#the-deployment-contract)
- [ ] Each release's checks and rollback triggers
- [ ] The architecture skill's swift_ci.sh build and test, with --library for a library and POSTGRES_* and VALKEY_* for a service (SKILL.md#tests); fix and repeat until both pass
```
