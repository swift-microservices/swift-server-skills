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

# Joins a call's wrapped arguments, as check_skill.py does for the skill's examples, and
# finds a try or await that starts an argument.
effects_in_arguments='
function flush() {
    if (joined ~ /(\(|[A-Za-z0-9_]: |, )(try|await) /) {
        print file ":" start ": " joined
    }
    joined = ""
}
FNR == 1 { flush(); in_string = 0 }
{
    line = $0
    quotes = gsub(/"""/, "&", line)
    if (quotes % 2 == 1) { in_string = !in_string; flush(); next }
    if (in_string) next

    code = $0
    gsub(/"([^"\\]|\\.)*"/, "\"\"", code)
    sub(/\/\/.*$/, "", code)
    sub(/^[[:space:]]+/, "", code)
    sub(/[[:space:]]+$/, "", code)

    if (joined != "" && (joined ~ /[(,]$/ || code ~ /^\)/)) {
        separator = (joined ~ /\($/ || code ~ /^\)/) ? "" : " "
        joined = joined separator code
    } else {
        flush()
        joined = code
        file = FILENAME
        start = FNR
    }
}
END { flush() }
'

report "Build, then call: no try or await inside a call's arguments" "$(
    run_awk "$effects_in_arguments" "$(swift_files)"
)"

# The first string after a use case's error log call, on its line or a following one.
unknown_error_messages='
FNR == 1 { pending = 0 }
{
    line = $0
    if (!pending) {
        if (!match(line, /[Ll]ogger(\.current)?\.error\(/)) next
        pending = 1
        start = FNR
        line = substr(line, RSTART + RLENGTH)
    }
    if (match(line, /"[^"]*"/)) {
        message = substr(line, RSTART + 1, RLENGTH - 2)
        if (message !~ /^[A-Z][A-Za-z -]* failed: unknown error$/) {
            print FILENAME ":" start ": " message
        }
        pending = 0
    }
}
'

report "A use case's error line reads \"<Activity> failed: unknown error\"" "$(
    run_awk "$unknown_error_messages" "$(swift_files -name '*UseCase.swift')"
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

# lines <pattern> <find arguments>: prints file:line: text for each matching line.
lines() {
    pattern=$1
    shift
    files=$(swift_files "$@")
    [ -n "$files" ] || return 0
    echo "$files" | tr '\n' '\0' | xargs -0 grep -nE "$pattern" /dev/null | sed -E 's/:[[:space:]]+/: /'
}

report "Absence is an optional, never \"\", -1 or a distant date" "$(
    lines '\?\? *(""|-1([^0-9]|$))|\.distant(Past|Future)'
)"

# code_lines <pattern> <find arguments>: like lines, without whole-line comments.
code_lines() {
    lines "$@" | grep -vE '^[^:]+:[0-9]+: ?//'
}

report "No try? hides a failure" "$(
    code_lines '(^|[^A-Za-z0-9_])try\?'
)"

report "No force unwrap or as!" "$(
    code_lines '(as!|[])]!([^=]|$)|[A-Za-z0-9_]!([]).,[]|[[:space:]]*$))'
)"

report "A switch over a use case's error has no default, in a handler, an event handler, an activity or a controller" "$(
    code_lines '^[[:space:]]*default:' -path 'Sources/*GRPC/*' ! -path '*/Protobuf/*' ! -path '*/Clients/*'
    code_lines '^[[:space:]]*default:' -name '*EventHandler.swift'
    code_lines '^[[:space:]]*default:' -path 'Sources/*Core/Workflows/*'
    code_lines '^[[:space:]]*default:' -path 'Sources/GatewayHTTP/Controllers/*'
)"

report "An error's log line holds its description, never String(reflecting:)" "$(
    code_lines 'String\(reflecting:'
)"

# A repository method in Core with two parameters or more, none of them a command and none
# a page size, printed as one line.
repository_methods='
# A read is named for what it returns: book(id:) -> Book?, activeLoans(userID:) -> [Loan].
function is_read(    name, returned) {
    if (declaration !~ /->/) return 0
    name = declaration
    sub(/^.*func +/, "", name)
    sub(/[^A-Za-z0-9_].*$/, "", name)
    if (name ~ /^(create|insert|add|update|set|mark|save|store|replace|remove|delete|end|revoke|lock)([A-Z]|$)/) return 0
    returned = declaration
    sub(/^.*-> */, "", returned)
    gsub(/[^A-Za-z0-9_]/, " ", returned)
    sub(/^ *(KeyedPage|Page) +/, "", returned)
    sub(/^ +/, "", returned)
    sub(/ .*$/, "", returned)
    if (returned == "") return 0
    return index(tolower(name), tolower(returned)) > 0
}
function analyze(    rest, depth, i, c, previous, parameters, count) {
    rest = substr(declaration, index(declaration, "(") + 1)
    depth = 1
    parameters = ""
    previous = ""
    for (i = 1; i <= length(rest); i++) {
        c = substr(rest, i, 1)
        if (c == "(" || c == "[" || c == "<") depth++
        else if (c == ")" || c == "]" || (c == ">" && previous != "-")) {
            depth--
            if (depth == 0) break
        }
        if (c == "," && depth == 1) count++
        parameters = parameters c
        previous = c
    }
    if (parameters ~ /^[[:space:]]*$/) return
    if (count < 1) return
    if (parameters ~ /Command/ || parameters ~ /pageSize:/) return
    if (is_read()) return
    gsub(/[[:space:]]+/, " ", declaration)
    gsub(/\( /, "(", declaration)
    gsub(/ \)/, ")", declaration)
    sub(/^ /, "", declaration)
    sub(/ *\{.*$/, "", declaration)
    print FILENAME ":" start ": " declaration
}
/^[[:space:]]*(package |public )?func / {
    collecting = 1
    declaration = ""
    depth = 0
    opened = 0
    start = FNR
}
collecting {
    declaration = declaration " " $0
    line = $0
    opens = gsub(/\(/, "(", line)
    closes = gsub(/\)/, ")", line)
    depth += opens - closes
    if (opens > 0) opened = 1
    if (opened && depth <= 0) {
        analyze()
        collecting = 0
    }
}
'

review "each is a read; a write that takes more than an id takes a command" "$(
    run_awk "$repository_methods" "$(swift_files -path 'Sources/*Core/*' -name '*Repository.swift')"
)"

# A test file outside Mocks/ and Support/ named for no type's file in Sources/.
review "each test file is named for the one type it tests" "$(
    [ -d Tests ] || exit 0
    find Tests -type f -name '*Tests.swift' ! -path '*/Mocks/*' ! -path '*/Support/*' | sort | while read -r file; do
        tested=$(basename "$file" Tests.swift)
        [ -n "$(find Sources -type f -name "${tested}.swift" | head -n 1)" ] || echo "$file"
    done
)"

# Migrations' SQL, whose matches may hold for a reason a script can't see.
review "absence is a nullable column, never DEFAULT ''" "$(
    lines "DEFAULT ''"
)"

review "a policy is a predicate on the tenant and reads no role" "$(
    lines "current_setting\\('[^']*role" -path 'Sources/*Postgres/*'
)"

if [ "$failed" -eq 0 ]; then
    echo "Style checks passed."
fi

exit "$failed"
