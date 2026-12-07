# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Verify

```
- [ ] scripts/check_style.sh from the package's root, and swift-format's format and lint over every Swift file, Tests/ included (style.md#formatting)
- [ ] Fix and repeat until all pass; a warning in a dependency's code is a departure (style.md#warnings-from-dependencies)
- [ ] A check that couldn't run here, such as a missing swift-format, stays unticked, and the response says why
```

## Review code style

```
- [ ] scripts/check_style.sh from every package's root
- [ ] Each use case: typed throws and one catch per case (style.md#errors), every step inline in its body (style.md#reading-like-the-requirement)
- [ ] Package access and imports (style.md#access-control-and-imports); actors, Mutexes and unchecked concurrency (style.md#concurrency)
- [ ] Findings, each its own bullet with a file and line or an empty grep, the rule and the fix; change code only when asked
```
