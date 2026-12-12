#!/usr/bin/env bash
# Does a publish copy still work? (ticket 94)
#
# Usage: scripts/publish_check_copy.sh    (run inside the publish copy)
#
# The publish rules rewrite blob content everywhere, code and test fixtures
# included, so a rule can break the published tree while publish_verify.sh
# passes. This runs the copy's own `just check-published` with the copy set up
# like a public clone: the caller links the shared venv first, and here the
# names file (UNIFY_STATE_DIR), the shared caches (UNIFY_CACHE_DIR), the publish
# rules (UNIFY_PUBLISH_RULES) and the rest of the config dir (XDG_CONFIG_HOME)
# point at empty or absent directories. mise keeps its own config.
# Exit 0 = every check passed; 1 = a check failed, named on stderr.
# `just publish-github` runs this after publish_verify.sh and before
# publish_ff_check.sh, so a failure never reaches the push line.
set -euo pipefail

say() { echo "publish-check-copy: $*" >&2; }
[ -f justfile ] || { say "no justfile in $(pwd)"; exit 1; }

empty=$(mktemp -d -t unify-graph-public-XXXXXX)
trap 'rm -rf "$empty"' EXIT
mkdir "$empty/state" "$empty/cache" "$empty/config"
log="$empty/check.log"

rc=0
MISE_CONFIG_DIR="${MISE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/mise}" \
UNIFY_STATE_DIR="$empty/state" UNIFY_CACHE_DIR="$empty/cache" \
UNIFY_PUBLISH_RULES="$empty/no-rules" XDG_CONFIG_HOME="$empty/config" \
    just check-published 2>&1 | tee "$log" || rc=$?   # pipefail: just's status

if [ "$rc" -ne 0 ]; then
    failed=$(sed -n 's/^check-published: failed: //p' "$log" | tail -n 1)
    say "the cleaned copy fails: ${failed:-check-published (exit $rc)}"
    exit 1
fi
