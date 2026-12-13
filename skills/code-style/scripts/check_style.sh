#!/usr/bin/env bash
#
# Checks the code style rules a script can see in a package's sources. Run it from the
# package's root, beside Package.swift and Sources/:
#
#     check_style.sh
#
# Prints each violation under the rule it breaks, and exits 1 if there is any. Then prints
# each finding to check by hand under the rule it may break, without failing.

set -u

if [ "$#" -ne 0 ]; then
    echo "usage: check_style.sh" >&2
    exit 2
fi

if [ ! -d Sources ] || [ ! -f Package.swift ]; then
    echo "check_style.sh runs from a package's root, beside Package.swift and Sources/" >&2
    exit 2
fi

. "$(dirname "$0")/common.sh"

# swift_files <find arguments>: lists the Swift files under Sources/ that match, one per line.
swift_files() {
    find Sources -type f -name '*.swift' "$@" | sort
}

# run_awk <program> <files>: runs the program over the files, if there are any.
run_awk() {
    program=$1
    files=$2
    [ -n "$files" ] || return 0
    echo "$files" | tr '\n' '\0' | xargs -0 awk "$program"
}

# lines <pattern> <find arguments>: prints file:line: text for each matching line of code.
lines() {
    pattern=$1
    shift
    files=$(swift_files "$@")
    [ -n "$files" ] || return 0
    echo "$files" | tr '\n' '\0' | xargs -0 grep -nE "$pattern" /dev/null |
        sed -E 's/:[[:space:]]+/: /' | grep -vE '^[^:]+:[0-9]+: ?//'
}

# An argument starts a line or follows a parenthesis, a comma or a label.
report "An input, a command and a statement are bound to a let, then passed by name" "$(
    lines '(\(|, |[a-z][A-Za-z0-9]*: )[A-Z][A-Za-z0-9]*(UseCaseInput|Command|Statement)\(' | grep -vE '(let|var) [A-Za-z0-9]+(: [A-Za-z]+)? = |return '
)"

report "A use case, an activity and a handler await a value before passing it" "$(
    for pattern in '*UseCase.swift' '*Activities.swift'; do
        lines '(\(|[A-Za-z0-9_]: |, )(try )?await ' -name "$pattern"
    done
)"

# Declarations of a type at the file's top level, outside multi-line strings.
top_level_types='
function finish() {
    if (count > 1) print file ": " names
    count = 0
    names = ""
}
FNR == 1 { finish(); in_string = 0; file = FILENAME }
{
    line = $0
    quotes = gsub(/"""/, "&", line)
    if (quotes % 2 == 1) { in_string = !in_string; next }
    if (in_string) next

    if ($0 ~ /^((@[A-Za-z]+(\([^)]*\))?|public|package|internal|private|fileprivate|open|final|indirect|nonisolated) +)*(struct|enum|class|actor|protocol) +[A-Z]/) {
        name = $0
        sub(/^.*(struct|enum|class|actor|protocol) +/, "", name)
        sub(/[^A-Za-z0-9_].*$/, "", name)
        names = (count == 0) ? name : names ", " name
        count++
    }
}
END { finish() }
'

report "One top-level type per file" "$(
    run_awk "$top_level_types" "$(swift_files)"
)"

report "Every use case throws its own typed error" "$(
    swift_files -name '*UseCase.swift' | while read -r file; do
        grep -q 'async throws(' "$file" || echo "$file"
    done
)"

report "A switch over a use case's error has no default, in a controller or an activity" "$(
    lines '^[[:space:]]*default:' -path 'Sources/Gateway/Controllers/*'
    lines '^[[:space:]]*default:' -name '*Activities.swift'
)"

report "Values spell Id, types ID" "$(
    lines '(let|var) +[a-z][A-Za-z0-9]*ID(s)?[ :]' ! -path 'Sources/Gateway/*'
)"

# Two mistakes the compiler refuses, found here where the package can't be built.
report "A file that uses a Foundation type or its member imports it" "$(
    lines '\.uuidString|[^A-Za-z.](UUID|Date|Data)(\(|\.now)|\.addingTimeInterval\(|: (UUID|Date|Data)[?,)]?$' | cut -d: -f1 | sort -u | while read -r file; do
        grep -qE 'import Foundation(Essentials)?$' "$file" || echo "$file"
    done
)"

report "A package workflow or activity container imports Temporal as package" "$(
    swift_files | while read -r file; do
        grep -qE '^@(Workflow|ActivityContainer)' "$file" || continue
        grep -qE '^package (struct|final class)' "$file" || continue
        grep -qE '^package import Temporal$' "$file" || echo "$file"
    done
)"

review "absence is an optional" "$(
    lines '\?\? *(""|-1([^0-9]|$))|\.distant(Past|Future)'
)"

review "no try? hides a failure" "$(
    lines '(^|[^A-Za-z0-9_])try\?'
)"

review "a force unwrap is of a constant" "$(
    lines '(as!|[])]!([^=]|$)|[A-Za-z0-9_]!([]).,[]|[[:space:]]*$))'
)"

review "String(reflecting:) is only in the line that logs an unexpected failure" "$(
    lines 'String\(reflecting:' ! -name 'ErrorMiddleware.swift'
)"

review "each is in an adapter target, with its reason on the line above" "$(
    lines '@unchecked Sendable|nonisolated\(unsafe\)|@preconcurrency'
)"

if [ "$failed" -eq 0 ]; then
    echo "Style checks passed."
fi

exit "$failed"
