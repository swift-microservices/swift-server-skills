#!/usr/bin/env python3
"""Checks the swift-server-skills plugin's skills against the authoring rules in CLAUDE.md.

Run from anywhere after every change to a skill, and fix until it passes:

    python3 .github/scripts/check_skill.py

For each skill in skills/ it checks what a script can: the frontmatter, the size of SKILL.md and of
each reference, the references and their Contents lists, links and anchors, the references and scripts
its checklists name, pinned package-runner commands, Codex's agents/openai.yaml, the style of every
Swift example and the terms the skills no longer use. Across the skills it checks that no link reaches
into a sibling's folder, that no two descriptions claim the same task, that each line running another
skill's checklist names one that exists, that the skills each checklist line loads fit together in
what compaction keeps, and that nothing asks for more than four subagents at once. It also checks the
plugin's subagents and manifests, runs skill-creator's quick_validate.py on each skill when
QUICK_VALIDATE names it, and runs claude plugin validate --strict. It exits non-zero when any check
fails. The review that needs judgment is the checklist in CLAUDE.md.
"""

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKILLS = ROOT / "skills"
PLUGIN_NAME = "swift-server-skills"

# Limits from the Agent Skills specification and Claude Code's skill loading.
MAX_NAME = 64
MAX_DESCRIPTION = 700  # below the specification's 1,024: the listing is paid on every turn
TRIGGER_WINDOW = 60  # some harnesses list only a description's first 60 characters
MAX_SKILL_LINES = 500
MAX_SKILL_TOKENS = 5000  # recommended for SKILL.md; also what compaction keeps of each skill
MAX_REFERENCE_TOKENS = 5000  # a reference is read whole, in one call
MAX_CHECKLIST_TOKENS = 25000  # what compaction keeps across every skill a task invoked
CHARS_PER_TOKEN = 2.7  # Claude's tokenizer measured 2.71 to 2.99 on these skills; SkillEvaluator's 4 undercounts
CONTENTS_AFTER_LINES = 100
MAX_CONCURRENT_AGENTS = 4  # the most subagents a skill may ask for at once

# Shapes the skills replaced; the organization's name, swift-microservices, stays.
RETIRED_TERMS = re.compile(r"(?<!swift-)\bmicroservices?\b|\bKafka\b|XInternalService|\bXGRPC\b|\bXProtos\b|\bVapor\b|\bTemporal(?:Client|Worker)\.Configuration\(config:", re.I)

failures: list[str] = []


def fail(message: str) -> None:
    failures.append(message)


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def relative(path: Path) -> str:
    return str(path.relative_to(ROOT))


def skill_folders() -> list[Path]:
    return sorted(path.parent for path in SKILLS.glob("*/SKILL.md"))


def outside_code(text: str):
    """Yields (line number, line) for lines outside fenced code blocks."""
    in_code = False
    for number, line in enumerate(text.splitlines(), 1):
        if line.startswith("```"):
            in_code = not in_code
            continue
        if not in_code:
            yield number, line


def swift_lines(text: str):
    """Yields (line number, line) for lines inside ```swift blocks, outside multi-line strings."""
    in_swift = in_string = False
    for number, line in enumerate(text.splitlines(), 1):
        if line.startswith("```"):
            in_swift = line.strip() == "```swift" if not in_swift else False
            continue
        if not in_swift:
            continue
        if line.count('"""') % 2 == 1:
            in_string = not in_string
            continue
        if not in_string:
            yield number, line


def slug(heading: str) -> str:
    text = re.sub(r"[`*_]", "", heading.strip().lower())
    text = re.sub(r"[^\w\- ]", "", text)
    return text.replace(" ", "-")


def headings(text: str, level: str = "#") -> list[str]:
    return [line.lstrip("#").strip() for _, line in outside_code(text) if re.match(rf"{level}{{1,6}} ", line)]


def section(text: str, heading: str) -> str:
    """The text under a ## heading, its ### headings included."""
    start = text.find(f"\n## {heading}\n")
    if start == -1:
        return ""
    end = text.find("\n## ", start + 1)
    return text[start:end] if end != -1 else text[start:]


# MARK: - Frontmatter


def parse_yaml(skill_md: Path) -> None:
    try:
        import yaml
    except ImportError:
        yaml = None

    frontmatter = re.match(r"---\n(.*?)\n---\n", read(skill_md), re.S)
    if yaml is not None and frontmatter:
        try:
            yaml.safe_load(frontmatter.group(1))
        except yaml.YAMLError as error:
            fail(f"{relative(skill_md)}: frontmatter is not valid YAML: {str(error)[:200]}")
    elif shutil.which("ruby"):
        script = 'require "yaml"; YAML.safe_load(File.read(ARGV[0], encoding: "UTF-8")[/\\A---\\n(.*?)\\n---\\n/m, 1])'
        result = subprocess.run(["ruby", "-e", script, str(skill_md)], capture_output=True, text=True)
        if result.returncode != 0:
            fail(f"{relative(skill_md)}: frontmatter is not valid YAML: {result.stderr.strip()[:200]}")
    elif os.environ.get("CI"):
        fail("frontmatter: CI needs PyYAML or ruby to parse the YAML")
    else:
        print(f"{relative(skill_md)}: YAML not parsed, no PyYAML or ruby")


def check_frontmatter(skill: Path, skill_text: str) -> str:
    where = relative(skill / "SKILL.md")
    match = re.match(r"---\n(.*?)\n---\n", skill_text, re.S)
    if not match:
        fail(f"{where}: the frontmatter must open the file between --- lines")
        return ""

    fields = {}
    for line in match.group(1).splitlines():
        key, separator, value = line.partition(":")
        if line.startswith(" ") or not separator or not re.fullmatch(r"[a-z][a-z0-9_-]*", key):
            fail(f"{where}: keep each frontmatter field on one line: {line[:60]}")
        else:
            value = value.strip()
            # A value holding ": " is quoted, as YAML requires; the checks read the text inside.
            fields[key] = value[1:-1].replace('\\"', '"') if len(value) > 1 and value[0] == value[-1] == '"' else value

    if set(fields) != {"name", "description"}:
        fail(f"{where}: the frontmatter holds only name and description, found {sorted(fields)}")

    name = fields.get("name", "")
    if len(name) > MAX_NAME or not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", name):
        fail(f"{where}: name {name!r} must be at most {MAX_NAME} lowercase letters, digits and single hyphens")
    if name != skill.name:
        fail(f"{where}: name {name!r} must match the folder {skill.name!r}")
    if "anthropic" in name or "claude" in name:
        fail(f"{where}: name may not contain anthropic or claude")

    description = fields.get("description", "")
    if not 0 < len(description) <= MAX_DESCRIPTION:
        fail(f"{where}: description is {len(description)} characters, at most {MAX_DESCRIPTION}")
    if re.search(r"[<>]", description):
        fail(f"{where}: description may not contain angle brackets or XML tags")
    if re.match(r"(I|You|We|This skill)\b", description):
        fail(f"{where}: description is written in the third person, starting with what the skill does")
    trigger = description.find("Use when")
    if not 0 <= trigger <= TRIGGER_WINDOW - len("Use when"):
        fail(f"{where}: description says when to use the skill (Use when …) within its first {TRIGGER_WINDOW} characters")

    parse_yaml(skill / "SKILL.md")
    return description


# MARK: - SKILL.md size


def check_skill_size(skill: Path, skill_text: str) -> None:
    where = relative(skill / "SKILL.md")
    lines = skill_text.count("\n")
    tokens = len(skill_text) / CHARS_PER_TOKEN
    if lines > MAX_SKILL_LINES:
        fail(f"{where}: {lines} lines, under {MAX_SKILL_LINES}")
    if tokens > MAX_SKILL_TOKENS:
        fail(f"{where}: about {tokens:.0f} tokens, under {MAX_SKILL_TOKENS}")

    if list((skill / "references").glob("*.md")) and "\n## References" not in skill_text:
        fail(f"{where}: no References section")
    for heading in ["Instructions", "Examples", "Checklists"]:
        if f"\n## {heading}\n" not in skill_text:
            fail(f"{where}: no {heading} section")
    print(f"{where}: {lines} lines, about {tokens:.0f} tokens")


# MARK: - References


def check_references(skill: Path, skill_text: str, readme_text: str) -> None:
    references_section = section(skill_text, "References")
    for path in sorted((skill / "references").glob("*.md")):
        link = f"references/{path.name}"
        if f"]({link})" not in references_section:
            fail(f"{relative(path)}: not listed in its SKILL.md's References table")
        if f"{skill.name}/{link}" not in readme_text and path.name not in readme_text:
            fail(f"{relative(path)}: not named in README.md's layout")

        text = read(path)
        tokens = len(text) / CHARS_PER_TOKEN
        if tokens > MAX_REFERENCE_TOKENS:
            fail(f"{relative(path)}: about {tokens:.0f} tokens, under {MAX_REFERENCE_TOKENS}; split it by topic")
        if text.count("\n") <= CONTENTS_AFTER_LINES and "\n## Contents\n" not in text:
            continue
        listed = re.search(r"## Contents\n((?:- .*\n)+)", text)
        sections = [line[3:].strip() for _, line in outside_code(text) if line.startswith("## ") and line != "## Contents"]
        items = [line[2:].strip() for line in listed.group(1).splitlines()] if listed else []
        if items != sections:
            fail(f"{relative(path)}: its Contents list must match its ## headings, in order")


# MARK: - Links and anchors


LINK = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")


def check_links(files: list[Path]) -> None:
    for path in files:
        for number, line in outside_code(read(path)):
            for target in LINK.findall(line):
                if target.startswith(("http://", "https://", "mailto:")):
                    continue
                file_part, _, anchor = target.partition("#")
                destination = (path.parent / file_part).resolve() if file_part else path
                if not destination.exists():
                    fail(f"{relative(path)}:{number}: no file for {target}")
                elif anchor and destination.suffix == ".md":
                    anchors = {slug(heading) for heading in headings(read(destination))}
                    if anchor not in anchors:
                        fail(f"{relative(path)}:{number}: no heading for #{anchor}")


def check_links_stay_inside(skill: Path) -> None:
    """Checks that a skill links only into its own folder: a sibling is named, never linked (CLAUDE.md)."""
    for path in sorted(skill.rglob("*.md")):
        for number, line in outside_code(read(path)):
            for target in LINK.findall(line):
                file_part = target.partition("#")[0]
                if not file_part or target.startswith(("http://", "https://", "mailto:")):
                    continue
                destination = (path.parent / file_part).resolve()
                if skill.resolve() not in [destination, *destination.parents]:
                    fail(f"{relative(path)}:{number}: links outside its skill ({target}); name the sibling skill instead")


def check_checklist_references(skill: Path, skill_text: str) -> None:
    """Checks the references and scripts the checklists name, which sit in code fences."""
    where = relative(skill / "SKILL.md")
    for title, items in checklists(skill_text).items():
        for item in items:
            for name, anchor in re.findall(r"\b([a-z-]+\.md)(?:#([\w-]+))?", item):
                path = skill / "references" / name
                if not path.exists():
                    fail(f"{where}: {title}: no reference named {name}")
                elif anchor and anchor not in {slug(heading) for heading in headings(read(path))}:
                    fail(f"{where}: {title}: no heading for {name}#{anchor}")
            for owner, script in re.findall(r"(?:[Tt]he ([a-z-]+) skill's )?(scripts/[\w.-]+)", item):
                if not (SKILLS / (owner or skill.name) / script).exists():
                    fail(f"{where}: {title}: no script at {owner or skill.name}/{script}")


def check_retired_terms(files: list[Path]) -> None:
    for path in files:
        for number, line in enumerate(read(path).splitlines(), 1):
            if match := RETIRED_TERMS.search(line):
                fail(f"{relative(path)}:{number}: says {match.group(0)!r}, which the skills no longer teach")


def check_pinned_commands(files: list[Path]) -> None:
    """Checks that every package-runner command pins a released version, so it can't run a newer, compromised release."""
    command = re.compile(r"\b(npx|bunx|uvx)\s+(?:-\S+\s+)*([^\s`]+)")
    for path in files:
        for number, line in enumerate(read(path).splitlines(), 1):
            for runner, package in command.findall(line):
                if "@" not in package[1:] and "==" not in package:
                    fail(f"{relative(path)}:{number}: {runner} {package} pins no version; name a released one ({package}@<version>)")


# MARK: - Descriptions across skills


def task_phrases(description: str) -> set[str]:
    """The phrases of a description's Use when sentence, each a task the skill claims."""
    start = description.find("Use when")
    if start == -1:
        return set()
    sentence = re.split(r"\.(?:\s|$)", description[start + len("Use when") :], maxsplit=1)[0]
    phrases = re.split(r",\s*", sentence)  # list items; "adding or changing a route" stays one task
    return {re.sub(r"^(or|and)\s+", "", phrase.strip().lower()) for phrase in phrases if phrase.strip()}


def check_descriptions_apart(descriptions: dict[str, str]) -> None:
    claimed: dict[str, str] = {}
    for name, description in sorted(descriptions.items()):
        for phrase in sorted(task_phrases(description)):
            if phrase in claimed and claimed[phrase] != name:
                fail(f"descriptions: {claimed[phrase]} and {name} both claim {phrase!r}; give the task to one skill")
            claimed.setdefault(phrase, name)


# MARK: - Checklists' skills


def checklists(skill_text: str) -> dict[str, list[str]]:
    """Each checklist under a SKILL.md's ## Checklists: its ### title and its items."""
    found: dict[str, list[str]] = {}
    title, in_fence = "", False
    for line in section(skill_text, "Checklists").splitlines():
        if line.startswith("### "):
            title, in_fence = line[4:].strip(), False
            found[title] = []
        elif line.startswith("```"):
            in_fence = not in_fence
        elif in_fence and title and line.startswith("- ["):
            found[title].append(line)
    return found


def check_checklists(skill: Path, skill_text: str) -> None:
    found = checklists(skill_text)
    if not found or not all(found.values()):
        fail(f"{relative(skill / 'SKILL.md')}: each ### under Checklists holds one checklist, in a fence of - [ ] items")


def named_skills(items: list[str], names: set[str]) -> set[str]:
    """The sibling skills a checklist's items name, as in "the x and y skills" or "the x skill's"."""
    named: set[str] = set()
    for item in items:
        for phrase in re.findall(r"\b[Tt]he ([a-z, -]+?) skills?\b", item):
            named |= {word for word in re.split(r",\s*|\s+and\s+|\s+or\s+", phrase) if word in names}
    return named


def check_checklist_budgets(skill_texts: dict[str, str]) -> None:
    """Checks that the skills each checklist line loads fit in what compaction keeps across every invoked skill (CLAUDE.md).

    A line loads its checklist's skill, the skills Verify names, which load before the first item, and
    the skills the line names, which load as it starts; a line that runs another skill's checklist
    loads that skill, and that checklist's own lines are checked under its skill.
    """
    names = set(skill_texts)
    tokens = {name: len(text) / CHARS_PER_TOKEN for name, text in skill_texts.items()}
    verify_items = checklists(skill_texts.get("delivery", "")).get("Verify", [])
    verify = named_skills(verify_items, names) | {"delivery"}

    largest = (0.0, "")
    for name, text in sorted(skill_texts.items()):
        for title, items in checklists(text).items():
            for item in items:
                loaded = named_skills([item], names) | {name} | verify
                total = sum(tokens[skill] for skill in loaded)
                largest = max(largest, (total, f"{name}'s {title}: {item[6:60]}…, {len(loaded)} skills"))
                if total > MAX_CHECKLIST_TOKENS:
                    fail(
                        f"skills/{name}/SKILL.md: {title}'s line \"{item[6:60]}…\" loads {len(loaded)} skills, "
                        f"about {total:.0f} tokens of SKILL.md, over {MAX_CHECKLIST_TOKENS}: run a sibling's checklist "
                        f"as its own line, or move detail into references ({', '.join(sorted(loaded))})"
                    )
    print(f"checklists: the largest line is {largest[1]}, about {largest[0]:.0f} tokens")


def check_chains(skill_texts: dict[str, str]) -> None:
    """Checks that each line running another skill's checklist, "Run the x skill's <Checklist>", names one that exists."""
    titles = {name: list(checklists(text)) for name, text in skill_texts.items()}
    for name, text in sorted(skill_texts.items()):
        for title, items in checklists(text).items():
            for item in items:
                for sibling, rest in re.findall(r"\b[Rr]un the ([a-z-]+) skill's (.+)", item):
                    where = f"skills/{name}/SKILL.md: {title}"
                    if sibling == name or sibling not in titles:
                        fail(f"{where}: runs the {sibling} skill's checklist, but {sibling} isn't a sibling skill")
                    elif not any(re.match(rf"{re.escape(target)}(?=$|[:,]| )", rest) for target in titles[sibling]):
                        fail(f"{where}: runs the {sibling} skill's {rest[:40]}…, which isn't one of its checklists ({', '.join(titles[sibling])})")


# MARK: - Subagents


def check_concurrency(skill_texts: dict[str, str]) -> None:
    """Checks that nothing asks for more than MAX_CONCURRENT_AGENTS subagents at once."""
    for name, text in skill_texts.items():
        for title, items in checklists(text).items():
            areas = [item for item in items if item.startswith("- [ ] Area:")]
            if len(areas) > MAX_CONCURRENT_AGENTS:
                fail(f"skills/{name}/SKILL.md: {title} has {len(areas)} areas, one reviewer each; at most {MAX_CONCURRENT_AGENTS}")

    limit = re.compile(r"at most four at a time|one builder at a time")
    texts = {f"skills/{name}/SKILL.md": text for name, text in skill_texts.items() if f"{PLUGIN_NAME}:" in text}
    texts |= {relative(path): read(path) for path in (ROOT / "agents").glob("*.md")}
    for where, text in texts.items():
        if not limit.search(text):
            fail(f"{where}: runs subagents without saying how many at once: at most four at a time, or one builder at a time")
        if re.search(r"all at once", text):
            fail(f"{where}: says all at once; subagents run at most four at a time")


def frontmatter(text: str) -> dict[str, object]:
    """The keys of an agent file's YAML frontmatter: a scalar per key, or a list for a key followed by - items."""
    match = re.match(r"---\n(.*?)\n---\n", text, re.S)
    if not match:
        return {}
    keys: dict[str, object] = {}
    key = ""
    for line in match.group(1).splitlines():
        if item := re.match(r"\s+- (.+)", line):
            if isinstance(keys.get(key), list):
                keys[key].append(item.group(1).strip())
        elif pair := re.match(r"([a-zA-Z]+):\s*(.*)", line):
            key, value = pair.group(1), pair.group(2).strip()
            keys[key] = value if value else []
    return keys


def check_agents(skills: list[Path]) -> None:
    """Checks the plugin's subagents: each file in agents/ is in the marketplace entry, and each preloads skills that exist."""
    marketplace = json.loads(read(ROOT / ".claude-plugin" / "marketplace.json"))
    entry = next((item for item in marketplace.get("plugins", []) if item.get("name") == PLUGIN_NAME), {})
    listed = sorted(entry.get("agents", []))
    on_disk = sorted(f"./{relative(path)}" for path in (ROOT / "agents").glob("*.md"))
    if listed != on_disk:
        fail(f".claude-plugin/marketplace.json: the plugin entry's agents must list every file in agents/, {on_disk}, not {listed}")

    names = {skill.name for skill in skills}
    for path in sorted((ROOT / "agents").glob("*.md")):
        where = relative(path)
        keys = frontmatter(read(path))
        if keys.get("name") != path.stem:
            fail(f"{where}: its frontmatter's name must be {path.stem}, its file's name")
        if not keys.get("description"):
            fail(f"{where}: its frontmatter needs a description, which says when Claude uses the agent")
        preloaded = keys.get("skills", [])
        if not isinstance(preloaded, list) or not preloaded:
            fail(f"{where}: its frontmatter's skills must list the skills it preloads, one - item each")
            continue
        for skill in preloaded:
            if skill.partition(":")[0] != PLUGIN_NAME or skill.partition(":")[2] not in names:
                fail(f"{where}: preloads {skill}; name a skill of this plugin as {PLUGIN_NAME}:<skill>, so no user's skill of that name stands in")
        if path.name not in read(ROOT / "README.md"):
            fail(f"{where}: not named in README.md's layout")


# MARK: - Manifests


def check_manifests(skills: list[Path]) -> None:
    """Checks the marketplace entry, the plugin's only Claude Code manifest, against Codex's files and the skills on disk."""
    marketplace = json.loads(read(ROOT / ".claude-plugin" / "marketplace.json"))
    codex_plugin = json.loads(read(ROOT / ".codex-plugin" / "plugin.json"))
    codex_marketplace = json.loads(read(ROOT / ".agents" / "plugins" / "marketplace.json"))

    if (ROOT / ".claude-plugin" / "plugin.json").exists():
        fail(".claude-plugin/plugin.json: the marketplace entry is the plugin's manifest (strict false), so there is no plugin.json")

    entry = next((item for item in marketplace.get("plugins", []) if item.get("name") == PLUGIN_NAME), None)
    if entry is None:
        fail(f".claude-plugin/marketplace.json: no plugin entry named {PLUGIN_NAME}")
        return

    if entry.get("source") != "./" or entry.get("strict") is not False:
        fail('.claude-plugin/marketplace.json: the plugin entry takes "source": "./" and "strict": false')
    if not re.fullmatch(r"\d+\.\d+\.\d+", str(entry.get("version"))):
        fail(".claude-plugin/marketplace.json: the plugin entry's version must be a semantic version")
    listed = sorted(entry.get("skills", []))
    on_disk = [f"./{relative(skill)}" for skill in skills]
    if listed != on_disk:
        fail(f".claude-plugin/marketplace.json: the plugin entry's skills must list every skill in skills/, {on_disk}, not {listed}")

    for key in ["name", "version", "description", "license", "author", "repository", "keywords"]:
        if codex_plugin.get(key) != entry.get(key):
            fail(f".codex-plugin/plugin.json: its {key} must match the marketplace entry's")
    if codex_plugin.get("skills") != "./skills/":
        fail(".codex-plugin/plugin.json: its skills must be ./skills/")

    codex_entry = next((item for item in codex_marketplace.get("plugins", []) if item.get("name") == PLUGIN_NAME), None)
    if codex_entry is None:
        fail(f".agents/plugins/marketplace.json: no plugin entry named {PLUGIN_NAME}")
    elif codex_entry.get("source") != {"source": "local", "path": "./"}:
        fail(".agents/plugins/marketplace.json: the plugin entry's source must be the repository root")

    for skill in skills:
        if not (skill / "agents" / "openai.yaml").exists():
            fail(f"{relative(skill)}: no agents/openai.yaml, Codex's display name for the skill")


# MARK: - Swift examples


def logical_lines(lines: list[tuple[int, str]]):
    """Joins a call's wrapped arguments, so each argument is checked where it sits."""
    joined: list[tuple[int, str]] = []
    last_number = 0
    for number, line in lines:
        code = re.sub(r'"(?:[^"\\]|\\.)*"', '""', line).strip()
        previous = joined[-1][1] if joined else ""
        continues = number == last_number + 1 and "//" not in previous and (previous.endswith(("(", ",")) or code.startswith(")"))
        if continues:
            separator = "" if previous.endswith("(") or code.startswith(")") else " "
            joined[-1] = (joined[-1][0], previous + separator + code)
        else:
            joined.append((number, code))
        last_number = number
    return joined


def check_swift_examples(skill: Path) -> None:
    """Checks that each input, command and statement is bound to a let and passed by name, and that no argument awaits."""
    entity = re.compile(r"(?:\(|, |\b[a-z]\w*: )([A-Z]\w*(?:UseCaseInput|Command|Statement))\(")
    binding = re.compile(r"^(?:let|var) \w+(?:: \w+)? = |^return ")
    effect = re.compile(r"(\(|\w: |, )(?:try )?await ")
    declaration = re.compile(r"^\s*(var \w+\b.*|let \w+: [^=]+)$")

    for path in sorted(skill.rglob("*.md")):
        lines = list(swift_lines(read(path)))
        for number, code in logical_lines(lines):
            where = f"{relative(path)}:{number}"
            if effect.search(code):
                fail(f"{where}: an await inside an argument; bind the value to a let first")
            if (match := entity.search(code)) and not binding.match(code):
                fail(f"{where}: {match.group(1)}(…) inside an argument; bind it to a let first")

        for position, (number, line) in enumerate(lines):
            if declaration.match(line):
                following = [text.strip() for _, text in lines[position + 1 : position + 4]]
                if any(text.startswith("do {") for text in following) and not any("func " in text for text in following):
                    fail(f"{relative(path)}:{number}: declared before a do for its catches to fill; end each path in its own catch")


# MARK: - Validators


def check_quick_validate(skills: list[Path]) -> None:
    """Runs skill-creator's quick_validate.py, which CI downloads at a pinned commit, on each skill."""
    script = os.environ.get("QUICK_VALIDATE")
    if not script:
        if os.environ.get("CI"):
            fail("quick_validate: CI must set QUICK_VALIDATE to skill-creator's quick_validate.py")
        else:
            print("quick_validate: skipped, QUICK_VALIDATE names no script")
        return

    for skill in skills:
        result = subprocess.run([sys.executable, script, str(skill)], capture_output=True, text=True)
        if result.returncode != 0:
            fail(f"{relative(skill)}: quick_validate.py: {(result.stdout + result.stderr).strip()[:300]}")


def check_plugin() -> None:
    if not shutil.which("claude"):
        if os.environ.get("CI"):
            fail("plugin: CI must install Claude Code to run claude plugin validate")
        else:
            print("plugin: skipped, no claude command; run claude plugin validate --strict . yourself")
        return

    result = subprocess.run(["claude", "plugin", "validate", "--strict", str(ROOT)], capture_output=True, text=True)
    output = result.stdout + result.stderr
    if result.returncode != 0 or "Validation passed" not in output:
        fail(f"claude plugin validate --strict . failed:\n{output.strip()[-800:]}")


def main() -> int:
    skills = skill_folders()
    readme_text = read(ROOT / "README.md")
    documents = [ROOT / "README.md", ROOT / "CLAUDE.md"]
    if not skills:
        print("skills: none yet")

    descriptions: dict[str, str] = {}
    skill_texts: dict[str, str] = {}
    for skill in skills:
        skill_text = read(skill / "SKILL.md")
        skill_texts[skill.name] = skill_text
        descriptions[skill.name] = check_frontmatter(skill, skill_text)
        check_skill_size(skill, skill_text)
        check_references(skill, skill_text, readme_text)
        check_links_stay_inside(skill)
        check_checklists(skill, skill_text)
        check_checklist_references(skill, skill_text)
        check_swift_examples(skill)
        documents.extend(sorted(skill.rglob("*.md")))

    check_descriptions_apart(descriptions)
    check_checklist_budgets(skill_texts)
    check_chains(skill_texts)
    check_concurrency(skill_texts)
    check_agents(skills)
    check_retired_terms([ROOT / "README.md", *sorted((ROOT / "agents").glob("*.md")), *sorted(SKILLS.rglob("*.md"))])
    check_links(documents)
    check_pinned_commands(documents)
    check_manifests(skills)
    check_quick_validate(skills)
    check_plugin()

    for message in failures:
        print(f"FAIL {message}")
    print("All checks passed." if not failures else f"{len(failures)} checks failed.")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
