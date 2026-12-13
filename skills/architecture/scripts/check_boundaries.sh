#!/usr/bin/env bash
#
# Checks the boundaries between a modular monolith's modules that Package.swift can't state.
# Run it from the package's root with the project's name, the executable target's:
#
#     check_boundaries.sh <Project>
#     check_boundaries.sh Bookshelf
#
# Prints each violation under the rule it breaks, and exits 1 if there is any.

set -u

if [ "$#" -ne 1 ]; then
    echo "usage: check_boundaries.sh <Project>" >&2
    exit 2
fi

project=$1
if [ ! -f Package.swift ] || [ ! -d "Sources/$project" ]; then
    echo "check_boundaries.sh runs from the package's root, where Sources/$project is the executable" >&2
    exit 2
fi

. "$(dirname "$0")/common.sh"

# An import in any spelling: attributed, with an access level or a declaration's kind.
import_prefix='^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))? +)*((public|package|internal|fileprivate|private) +)?import( +(struct|class|enum|protocol|typealias|actor|func|var|let))?'
import_end='([.[:space:]]|$)'

# Every target but the project's own, and the modules: each XCore names one.
targets=$(for directory in Sources/*/; do basename "$directory"; done | grep -v "^${project}")
modules=$(echo "$targets" | grep 'Core$' | sed 's/Core$//')
cores=$(echo "$targets" | grep 'Core$' | tr '\n' '|' | sed 's/|$//')
all_targets=$(echo "$targets" | tr '\n' '|' | sed 's/|$//')

# module_of <target>: the longest module name the target starts with.
module_of() {
    owner=""
    for module in $modules; do
        case "$1" in
        "$module"*) [ "${#module}" -gt "${#owner}" ] && owner=$module ;;
        esac
    done
    echo "$owner"
}

# imports <target> <names> <allowed>: the target's imports of the names that aren't allowed.
imports() {
    grep -rnE --include='*.swift' "${import_prefix} +($2)${import_end}" "Sources/$1" 2>/dev/null |
        grep -vE "import( +[a-z]+)? +($3)${import_end}"
}

# Lives in a function because macOS's bash 3.2 can't parse a case inside $(…).
sibling_imports() {
    for target in $targets; do
        module=$(module_of "$target")
        case "$target" in
        *Core) allowed="$target" ;;
        Gateway | "$module") allowed="${cores}|${target}" ;;
        *) allowed="${cores}|${module:-$target}" ;;
        esac
        imports "$target" "$all_targets" "$allowed"
    done
}

report "A target reaches another module only through its XCore, and an XCore reaches none" "$(sibling_imports)"

# Libraries only some targets may import: <names> <a pattern of the targets that may>.
library_imports() {
    for target in $targets; do
        echo "$target" | grep -qE "$2" || imports "$target" "$1" '-'
    done
}

report "Only the executable reads configuration" "$(library_imports 'Configuration' '^$')"
report "Only XPostgres imports Postgres" "$(library_imports 'PostgresNIO|PersistencePostgres|PostgresMigrations' 'Postgres$')"
report "Only Gateway imports Hummingbird" "$(library_imports 'Hummingbird|HummingbirdAuth' '^Gateway$')"
report "Only a module's implementation and the executable import Temporal" "$(library_imports 'Temporal' "^($(echo $modules | tr ' ' '|'))\$")"

report "Workflows holds no tables" "$(
    [ ! -d Sources/WorkflowsPostgres ] || echo "Sources/WorkflowsPostgres"
    imports Workflows Persistence '-'
)"

report "Only the executable builds a Temporal client or worker" "$(
    grep -rnE '(^|[^A-Za-z])(TemporalClient(\.connect)?|TemporalWorker)\(' Sources 2>/dev/null | grep -v "^Sources/${project}/"
)"

report "Every use case has its protocol, with typed throws, in XCore" "$(
    for module in $modules; do
        find "Sources/$module" -name '*UseCase.swift' 2>/dev/null | while read -r file; do
            name=$(basename "$file" .swift)
            declaration=$(find "Sources/${module}Core" -name "${name}Protocol.swift")
            if [ -z "$declaration" ]; then
                echo "$file: no ${name}Protocol in ${module}Core"
            elif ! grep -q 'throws(' "$declaration"; then
                echo "$declaration: throws no typed error"
            fi
        done
    done
)"

report "Repository protocols stay inside their module" "$(
    grep -rnE 'protocol +[A-Za-z0-9_]+Repository([^A-Za-z0-9_]|$)' Sources/*Core 2>/dev/null
)"

report "The gateway names use case protocols only" "$(
    grep -rnE 'any +[A-Za-z0-9_]+(Repository|Database|UseCase)([^A-Za-z0-9_]|$)' Sources/Gateway 2>/dev/null
)"

# A schema is named for its module, so a statement naming another's reads its tables.
report "A module's statements name its own schema" "$(
    for target in $(echo "$targets" | grep 'Postgres$'); do
        module=$(module_of "$target")
        for other in $modules; do
            [ "$other" = "$module" ] && continue
            schema=$(echo "$other" | tr '[:upper:]' '[:lower:]')
            grep -rnE "(FROM|INTO|UPDATE|JOIN|TABLE|REFERENCES) +(IF (NOT )?EXISTS +)?${schema}\." "Sources/$target" 2>/dev/null
        done
    done
)"

report "Every Foundation import is the conditional one" "$(
    grep -rlE '^(@[A-Za-z_]+ )*([a-z]+ )*import( [a-z]+)? Foundation(\.|$)' Sources 2>/dev/null | while read -r file; do
        grep -q 'canImport(FoundationEssentials)' "$file" || echo "$file"
    done
)"

report "No unstructured tasks" "$(
    grep -rnE '(^|[^A-Za-z.])Task(<[^>]*>)?(\.(detached|immediate|immediateDetached))? *[({]' Sources 2>/dev/null
)"

report "No target defaults to the main actor" "$(grep -n 'defaultIsolation' Package.swift)"

if [ "$failed" -eq 0 ]; then
    echo "Boundary checks passed."
fi

exit "$failed"
