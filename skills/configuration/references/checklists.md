# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it.

## Add a setting

```
- [ ] The key, named as Keys gives it, in the scope of the type it configures
- [ ] A type's reader: the library's own, read from its source for the resolved release, or Type+ConfigReader.swift with its keys in its doc comment (readers.md); a plain value the root passes on as read, a throwing read in the root (Readers)
- [ ] A deployment's layout or a tuning value in InMemoryProvider.applicationDefaults; a host of another system or a secret left required (Defaults)
- [ ] A secret as a file whose path is the key (the security skill's secrets)
- [ ] The value built in the root's section for its type, and passed down as a typed value (the executable skill's composition root)
- [ ] The delivery skill's Verify
```
