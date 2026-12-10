#!/usr/bin/env bash
# Verify that a history is safe for the public GitHub mirror (ticket 33).
#
# Usage: scripts/publish_verify.sh <rev>      (run inside the repo to check)
#
# Checks every commit reachable from <rev>, not only commits a remote lacks.
# Shared by `just publish-github` (after the rewrite) and scripts/hooks/pre-push,
# so the two cannot drift. Rules live outside the repo, because they name what
# they hide:
#   ${UNIFY_PUBLISH_RULES:-~/.config/unify-graph/publish}/{mailmap,replace-text.txt,replace-message.txt}
# Reports counts only, never the private strings. Exit 0 = safe, 1 = not safe
# (or rules missing), 2 = usage error.
set -euo pipefail

rev="${1:?usage: publish_verify.sh <rev>}"
rules="${UNIFY_PUBLISH_RULES:-${XDG_CONFIG_HOME:-$HOME/.config}/unify-graph/publish}"
say() { echo "publish-verify: $*" >&2; }

for f in mailmap replace-text.txt replace-message.txt; do
    [ -f "$rules/$f" ] || { say "missing rules file $rules/$f"; exit 1; }
done
git rev-parse -q --verify "$rev^{commit}" >/dev/null || { say "not a commit: $rev"; exit 2; }

fail=0
n=$(git log --format=%h "$rev" -- 'docs/*outreach*' | wc -l)
[ "$n" -eq 0 ] || { say "$n commits touch outreach drafts or notes"; fail=1; }

# Identities: every author/committer email must be a canonical (left-hand) mailmap email.
allowed=$(grep -o '^[^<]*<[^>]*>' "$rules/mailmap" | grep -o '<[^>]*>' | tr -d '<>' | sort -u || true)
if [ -z "$allowed" ]; then
    say "mailmap names no project identity"; fail=1
else
    n=$(git log --format='%ae%n%ce' "$rev" | sort -u | { grep -v -x -F "$allowed" || true; } | wc -l)
    [ "$n" -eq 0 ] || { say "$n identities not mapped to the project identity"; fail=1; }
fi

# Replace rules (git-filter-repo syntax): no left-hand side may match the history
# (identities, messages, and every patch, merge resolutions included).
hist=$(mktemp -t unify-graph-verify-XXXXXX)
trap 'rm -f "$hist"' EXIT
git log -p --cc --no-color --no-ext-diff --no-textconv \
    --format='%an %ae %cn %ce%n%B' "$rev" >"$hist"
for file in replace-text.txt replace-message.txt; do
    i=0
    while IFS= read -r rule || [ -n "$rule" ]; do
        i=$((i+1)); [ -n "$rule" ] || continue
        lhs="${rule%%==>*}"
        case "$lhs" in
            regex:*) pat="${lhs#regex:}"; pat="${pat//\\n/}"; n=$(grep -a -c -E -- "$pat" "$hist" || true) ;;
            literal:*) n=$(grep -a -c -F -- "${lhs#literal:}" "$hist" || true) ;;
            *) n=$(grep -a -c -F -- "$lhs" "$hist" || true) ;;
        esac
        [ "$n" -eq 0 ] || { say "$file rule $i matches $n lines"; fail=1; }
    done <"$rules/$file"
done

exit "$fail"
