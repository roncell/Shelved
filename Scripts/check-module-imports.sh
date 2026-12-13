#!/bin/bash
# Fails the build when a package module imports one of our modules it may not.
#
# Package.swift declares each target's dependencies, but Xcode doesn't
# enforce them: every package module lands in one build folder, so
# `import SearchFeature` inside DetailFeature compiles anyway. This script
# checks every `import` against the rules in CLAUDE.md and prints errors in
# "file:line: error:" form, so Xcode shows them on the line.
#
# Modules are found from the folders (Packages/<Module>, Packages/Features/<Module>),
# so a new module with no rule below fails the build instead of going unchecked.
# The rule table must match the dependencies in Packages/Package.swift; when
# they match, "only imports what the rules allow" is the same as "only imports
# what the manifest declares", which keeps build order sound.
#
# Run by the ModuleRules target before every app build, or by hand:
#   Scripts/check-module-imports.sh
set -uo pipefail

root="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}/Packages"

allowed() {
    case "$1" in
        Core | WidgetSupport) echo "" ;;
        DesignSystem | Data | Navigation) echo "Core" ;;
        Networking | Persistence) echo "Core Data" ;;
        *Feature) echo "Core DesignSystem Navigation Data" ;;
        *) echo "UNKNOWN" ;;
    esac
}

# name<TAB>directory for every module folder.
modules() {
    for dir in "$root"/*/; do
        name="$(basename "$dir")"
        [ "$name" = "Features" ] || printf '%s\t%s\n' "$name" "${dir%/}"
    done
    for dir in "$root"/Features/*/; do
        [ -d "$dir" ] && printf '%s\t%s\n' "$(basename "$dir")" "${dir%/}"
    done
}

ours=" $(modules | cut -f1 | tr '\n' ' ') "
status=0

# An import statement, after splitting lines on ";": optional attributes
# (with arguments, e.g. @_spi(X)), an optional access level, `import`, an
# optional kind (`import struct Core.MediaItem`), then the module name.
import_pattern='^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+((struct|class|enum|protocol|func|var|let|typealias)[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*)'

while IFS=$'\t' read -r module dir; do
    rules="$(allowed "$module")"
    if [ "$rules" = "UNKNOWN" ]; then
        echo "error: module $module ($dir) has no rule in Scripts/check-module-imports.sh; add one matching Package.swift"
        status=1
        continue
    fi
    rules=" $rules "

    while IFS= read -r file; do
        # Only lines mentioning `import` need the slow per-line check.
        # grep exits 1 for "no matches" (fine) and 2 when it can't read the file.
        matches="$(grep -n 'import' "$file" 2>/dev/null)"
        if [ $? -eq 2 ]; then
            echo "$file: error: can't read this file to check its imports"
            status=1
            continue
        fi
        while IFS= read -r match; do
            [ -n "$match" ] || continue
            line_number="${match%%:*}"
            line="${match#*:}"
            # Several statements can share a line: `import Core; import Data`.
            IFS=';' read -ra statements <<< "$line"
            for statement in ${statements[@]+"${statements[@]}"}; do
                [[ "$statement" =~ $import_pattern ]] || continue
                name="${BASH_REMATCH[7]}"
                if [[ "$ours" == *" $name "* && "$rules" != *" $name "* && "$name" != "$module" ]]; then
                    shown="$(allowed "$module")"
                    echo "$file:$line_number: error: $module may not import $name (allowed: ${shown:-nothing of ours})"
                    status=1
                fi
            done
        done <<< "$matches"
    done < <(find "$dir" -name '*.swift' -type f)
done < <(modules)

exit $status
