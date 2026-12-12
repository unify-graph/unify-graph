#!/usr/bin/env bash
# PostToolUse hook (ticket 96): after an Edit or Write to a .cue file, vet the package it
# belongs to. Root package: `cue vet ./...`; .kb: `cue vet -c=false .` (as `just vet`/`kb-vet`).
# Exit 2 shows the vet errors to Claude; exit 0 is silent. Other files pass straight through.
set -uo pipefail
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
file=$(python3 -I -c 'import json,sys
try: print((json.load(sys.stdin).get("tool_input") or {}).get("file_path",""))
except ValueError: print("")')
case "$file" in
    *.cue) ;;
    *) exit 0 ;;
esac
case "$file" in
    "$root"/.kb/*|.kb/*) dir="$root/.kb"; args=(vet -c=false .) ;;
    "$root"/*.cue|[!/]*.cue) dir="$root"; args=(vet ./...) ;;
    *) exit 0 ;;   # a .cue file outside this checkout
esac
if ! out=$(cd "$dir" && mise exec -- cue "${args[@]}" 2>&1); then
    echo "cue ${args[*]} failed in ${dir#"$root"/} after editing ${file#"$root"/}:" >&2
    printf '%s\n' "$out" | head -40 >&2
    exit 2
fi
exit 0
