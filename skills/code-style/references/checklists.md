# Checklists

Each task's checklist, which the agent copies into its response as [the instructions](../SKILL.md#instructions) give. The `.md` files a checklist names are references beside this one, and its scripts are in the skill's `scripts/`.

## Verify

```
- [ ] scripts/check_style.sh from the package's root, and swift-format lint (style.md#formatting)
- [ ] Fix and repeat until both pass; a warning in a dependency's code is a departure (style.md#warnings-from-dependencies)
- [ ] A check that couldn't run here, such as a missing swift-format, stays unticked, and the response says why
```

## Review code style

```
- [ ] scripts/check_style.sh from every package's root
- [ ] Each use case: typed throws, one catch per case, no helpers (style.md#errors)
- [ ] Package access and imports (style.md#access-control-and-imports); actors, Mutexes and unchecked concurrency (style.md#concurrency)
- [ ] Hand-rolled schemes (style.md#building-the-established-way)
- [ ] Findings, each with a file and line or an empty grep, the rule and the fix; change code only when asked
```
