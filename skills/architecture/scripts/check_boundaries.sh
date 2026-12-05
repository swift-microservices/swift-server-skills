#!/usr/bin/env bash
#
# Checks what SPM can't about a package's boundaries. Run it from a service's root, from
# the gateway's with Gateway as <X>, or from a modular monolith's with the project as <X>,
# which checks every module:
#
#     check_boundaries.sh <X> <Project>
#     check_boundaries.sh Loans Bookshelf
#     check_boundaries.sh Gateway Bookshelf
#     check_boundaries.sh Bookshelf Bookshelf
#
# Prints each violation under the rule it breaks, and exits 1 if there is any.

set -u

if [ "$#" -ne 2 ]; then
    echo "usage: check_boundaries.sh <X> <Project>" >&2
    exit 2
fi

if [ ! -d Sources ] || [ ! -f Package.swift ]; then
    echo "check_boundaries.sh runs from a package's root, beside Package.swift and Sources/" >&2
    exit 2
fi

project=$2
# An import in any spelling: indented, attributed, with an access level or a declaration's kind.
import_prefix='^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))? +)*((public|package|internal|fileprivate|private) +)?import( +(struct|class|enum|protocol|typealias|actor|func|var|let))?'
# What follows the module's name: a member, a comment or the line's end.
import_end='([.[:space:]]|$)'
temporal_import="${import_prefix} +Temporal${import_end}"
. "$(dirname "$0")/common.sh"

# A modular monolith's modules: each XCore names one, and GatewayHTTP is Gateway's.
modules() {
    for directory in Sources/*Core; do
        [ -d "$directory" ] || continue
        name=${directory#Sources/}
        echo "${name%Core}"
    done
    if [ -d Sources/GatewayHTTP ]; then
        echo Gateway
    fi
}

# targets_of <module>: the module's targets in a monolith, each owned by the longest module
# name it starts with. The project's shared targets and the contracts belong to no module.
targets_of() {
    for directory in Sources/*/; do
        directory=${directory%/}
        name=${directory#Sources/}
        case "$name" in
        "$project"* | *Protos) continue ;;
        esac
        owner=""
        for module in $all_modules; do
            case "$name" in
            "$module"*) [ "${#module}" -gt "${#owner}" ] && owner=$module ;;
            esac
        done
        if [ "$owner" = "$1" ]; then
            echo "$directory"
        fi
    done
}

# Lives in a function because macOS's bash 3.2 can't parse a case inside $(…).
own_module_imports() {
    for target in $scope; do
        [ -d "$target" ] || continue
        target=${target%/}
        name=${target#Sources/}
        if [ "$monolith" -eq 1 ]; then
            case "$name" in
            "${service}Core") allowed='[A-Za-z0-9]+Protos' ;;
            "$grpc") allowed="${service}Core|[A-Za-z0-9]+Protos" ;;
            "${service}Clients") allowed='[A-Za-z0-9]+Core' ;;
            GatewayHTTP) allowed=$gateway_imports ;;
            *) allowed="${service}Core" ;;
            esac
        else
            case "$name" in
            "$service") continue ;;
            "${service}Core") allowed="${service}Protos" ;;
            "$grpc") allowed="${service}Core|${service}Protos" ;;
            *) allowed="${service}Core" ;;
            esac
        fi
        grep -rnE "${import_prefix} +(${own_modules})${import_end}" "$target" 2>/dev/null |
            grep -vE "import( +[a-z]+)? +(${allowed})${import_end}"
    done
}

# check_targets <X> <directories>: the rules of one service's or one module's targets.
check_targets() {
    service=$1
    shift
    scope="$*"
    core="Sources/${service}Core"
    grpc="${service}GRPC"

    report "Temporal stays out of the adapter targets" "$(
        grep -rlE "$temporal_import" $scope 2>/dev/null | grep -vE "^(${core}|${executable})/"
    )"

    report "Only the executable builds a Temporal client or worker" "$(
        grep -rnE '(^|[^A-Za-z])(TemporalClient(\.connect)?|TemporalWorker)\(' $scope 2>/dev/null | grep -v "^${executable}/"
    )"

    report "An activity container stores only use case and port protocols and a Logger" "$(
        grep -rnE --include='*Activities.swift' '^    (private |package )?(let|var) [A-Za-z]+:' "$core/Workflows" 2>/dev/null |
            grep -E ': ([A-Z]|any [A-Za-z]*(Repository|Database|Scope)$)' |
            grep -v ': Logger$'
    )"

    report "Activities call system use cases only, so nothing in Workflows/ names a caller" "$(
        grep -rnE 'subject:|UserIdentity' "$core/Workflows" 2>/dev/null
    )"

    report "Ports/ declares only protocols and their error enums" "$(
        grep -rnE '^((public|package|internal|private|fileprivate|final|indirect) +)*(struct|class|actor|enum) +[A-Z]' "$core/Ports" 2>/dev/null |
            grep -vE 'enum +[A-Za-z0-9_]+Error *:'
    )"

    report "Every repository protocol in Core has its XRepositoryError beside it" "$(
        grep -rlE '^((public|package) +)?protocol +[A-Za-z0-9_]+Repository *:' "$core" 2>/dev/null | while read -r file; do
            name=$(sed -nE 's/^((public|package) +)?protocol +([A-Za-z0-9_]+Repository) *:.*/\3/p' "$file" | head -n 1)
            [ -f "$(dirname "$file")/${name}Error.swift" ] || echo "$file: no ${name}Error.swift beside it"
        done
    )"

    if [ "$monolith" -eq 1 ]; then
        report "A module's targets import no other module's target, but a contract in XCore, XGRPC and GatewayHTTP, and another's Core in XClients and, with direct calls, GatewayHTTP" "$(own_module_imports)"
    else
        report "Adapters import no sibling adapter, and only ${service}Core and ${grpc} import the contract" "$(own_module_imports)"
    fi

    report "Generated contract types stay in XGRPC, XCore's Events/, the gateway's HTTP target and the executable" "$(
        grep -rlE "${project}_[A-Za-z]+_V[0-9]+_" $scope 2>/dev/null |
            grep -vE "^(Sources/(${grpc}|${service}Core/Events|${service}HTTP)|${executable})/"
    )"

    if [ "$service" = Gateway ]; then
        report "The gateway routes to no XInternalService" "$(
            grep -rnE '[A-Za-z]InternalService' $scope 2>/dev/null
        )"
    fi

    if [ "$monolith" -eq 1 ]; then
        report "XClients holds another module's XInternalService, never its use case protocols" "$(
            grep -rnE '[A-Za-z]UseCaseProtocol' "Sources/${service}Clients" 2>/dev/null
        )"
    fi

    report "Only the executable reads configuration" "$(
        grep -rlE "${import_prefix} +Configuration${import_end}" $scope 2>/dev/null | grep -v "^${executable}/"
    )"

    report "Every use case protocol has typed throws" "$(
        for file in "$core"/*/UseCases/*/*UseCaseProtocol.swift; do
            [ -f "$file" ] || continue
            grep -q 'throws(' "$file" || echo "$file"
        done
    )"

    report "Every use case has its protocol in Core" "$(
        grep -rnoE '^((public|package) +)?struct +[A-Za-z0-9_]+UseCase([^A-Za-z0-9_]|$)' "$core" 2>/dev/null | while IFS= read -r match; do
            file=${match%%:*}
            name=$(echo "$match" | sed -nE 's/.*struct +([A-Za-z0-9_]+UseCase).*/\1/p')
            grep -rqE "protocol +${name}Protocol([^A-Za-z0-9_]|$)" "$core" || echo "$file: no ${name}Protocol"
        done
    )"

    report "Every repository Core names is a protocol declared in Core" "$(
        grep -rhoE 'any +[A-Za-z0-9_]+Repository([^A-Za-z0-9_]|$)' "$core" 2>/dev/null |
            sed -E 's/any +([A-Za-z0-9_]+Repository).*/\1/' | sort -u | while read -r name; do
                grep -rqE "protocol +${name}([^A-Za-z0-9_]|$)" "$core" || echo "${name}: named in ${core}, declared nowhere in it"
            done
    )"
}

if [ "$1" = "$project" ]; then
    # A modular monolith: one package, whose executable is named for the project.
    monolith=1
    executable="Sources/${project}"
    if [ ! -d "$executable" ]; then
        echo "check_boundaries.sh ${project} ${project} runs from a modular monolith's root, where Sources/${project} is the executable" >&2
        exit 2
    fi
    all_modules=$(modules)
    # Every target but the project's shared ones: what no module may import from another.
    own_modules=$(ls Sources | grep -v "^${project}" | tr '\n' '|' | sed 's/|$//')
    # GatewayHTTP names contracts over in-process gRPC, and use cases with direct calls.
    if ls -d Sources/*GRPC >/dev/null 2>&1; then
        gateway_imports='[A-Za-z0-9]+Protos'
    else
        gateway_imports='[A-Za-z0-9]+Core'
    fi
    for module in $all_modules; do
        # shellcheck disable=SC2046
        check_targets "$module" $(targets_of "$module")
    done
else
    monolith=0
    executable="Sources/$1"
    # What the package owns: its targets and its contract. A project product whose name
    # starts with the service's, such as BookshelfAuthentication beside a service named Book, is neither.
    own_modules="$(ls Sources | tr '\n' '|')${1}Protos"
    # shellcheck disable=SC2046
    check_targets "$1" $(for directory in Sources/*/; do echo "${directory%/}"; done)
fi

report "Every Foundation import is the conditional one, in Sources/ and Tests/" "$(
    grep -rlE '^(@[A-Za-z_]+ )*([a-z]+ )*import( [a-z]+)? Foundation(\.|$)' Sources Tests 2>/dev/null | while read -r file; do
        grep -q 'canImport(FoundationEssentials)' "$file" || echo "$file"
    done
)"

report "No unstructured tasks" "$(
    grep -rnE '(^|[^A-Za-z.])Task(\.detached)? *[({]' Sources 2>/dev/null
)"

report "No package defaults to the main actor" "$(grep -n 'defaultIsolation' Package.swift)"

unchecked=$(grep -rnE -B1 '@unchecked Sendable|nonisolated\(unsafe\)|@preconcurrency' Sources 2>/dev/null)
if [ -n "$unchecked" ]; then
    echo "REVIEW each is in an adapter target, with its reason on the line above"
    echo "$unchecked" | sed 's/^/  /'
fi

if [ "$failed" -eq 0 ]; then
    echo "Boundary checks passed."
fi

exit "$failed"
