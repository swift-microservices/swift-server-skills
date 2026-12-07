# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Add tests

```
- [ ] The target's test target, its dependencies, Mocks/ and Support/ (Test targets)
- [ ] A file per tested type, proving what its row lists, over what that row names (test-targets.md)
- [ ] Postgres or Valkey tests: the shared harness, against the server the test run starts (test-targets.md#a-services-test-targets)
- [ ] Workflow tests on TemporalTestKit's test server, and a changed workflow's replay of its recorded histories (test-targets.md#a-services-test-targets)
- [ ] A hand-written mock per protocol it needs, or the shared one from <Project>Testing (Mocks)
- [ ] The delivery skill's Verify
```
