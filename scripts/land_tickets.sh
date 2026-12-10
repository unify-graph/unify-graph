#!/usr/bin/env bash
# Land a ticket-files-only branch on forgejo/main (fast-forward, never forced).
#
# Usage: scripts/land_tickets.sh <branch>     (or: just land-tickets <branch>)
#
# Refuses unless:
#   - every path the branch changes relative to forgejo/main (added, modified,
#     deleted, or either side of a rename; rename detection is off) is under
#     docs/tasks/;
#   - the branch fast-forwards forgejo/main;
#   - the changed files pass the private-wording check (scripts/private_terms.py
#     against private-terms.txt in the publish rules dir; skipped with a note
#     when that file is absent);
#   - `just check-fast` passes on the branch tip.
# Anything else goes through the normal review-and-land flow.
#
# Test hooks (scripts/test_land_tickets.py only): LAND_TICKETS_REMOTE,
# LAND_TICKETS_CHECK (command run in the tip worktree), UNIFY_PUBLISH_RULES.
set -euo pipefail
branch="${1:?usage: land_tickets.sh <branch>}"
remote="${LAND_TICKETS_REMOTE:-forgejo}"
check_cmd="${LAND_TICKETS_CHECK:-just names-link >/dev/null 2>&1 || true; just check-fast}"
rules="${UNIFY_PUBLISH_RULES:-${XDG_CONFIG_HOME:-$HOME/.config}/unify-graph/publish}"
here="$(cd "$(dirname "$0")" && pwd)"
say() { echo "land-tickets: $*" >&2; }

git fetch -q "$remote"
tip=$(git rev-parse -q --verify "refs/remotes/$remote/$branch^{commit}") \
    || { say "no branch $remote/$branch"; exit 2; }
main=$(git rev-parse "refs/remotes/$remote/main^{commit}")

if [ "$tip" = "$main" ]; then say "$branch is already main; nothing to do"; exit 0; fi
git merge-base --is-ancestor "$main" "$tip" \
    || { say "refused: $branch does not fast-forward $remote/main; rebuild it on main"; exit 1; }

# Every changed path, both sides, no rename pairing: a `git mv` from code into
# docs/tasks/ shows as a deletion outside docs/tasks/ and is refused.
changed=$(git diff --no-renames --name-only -z "$main" "$tip" | tr '\0' '\n')
outside=$(printf '%s\n' "$changed" | grep -v '^docs/tasks/' | grep -v '^$' || true)
if [ -n "$outside" ]; then
    say "refused: $branch changes paths outside docs/tasks/:"
    printf '%s\n' "$outside" | sed 's/^/  /' >&2
    exit 1
fi

# Private wording: only the files the branch adds or modifies (deletions have
# no content on the tip).
present=$(git diff --no-renames --name-only --diff-filter=AM -z "$main" "$tip" | tr '\0' '\n' | grep -v '^$' || true)
if [ -n "$present" ]; then
    list=$(mktemp)
    printf '%s\n' "$present" > "$list"
    if ! python3 -I "$here/private_terms.py" "$tip" "$rules" --paths-from "$list"; then
        rm -f "$list"
        say "refused: private wording check failed on $branch"
        exit 1
    fi
    rm -f "$list"
fi

wt=$(mktemp -d -t unify-land-XXXXXX)/wt
git worktree add -q --detach "$wt" "$tip"
trap 'git worktree remove --force "$wt" >/dev/null 2>&1 || true' EXIT
( cd "$wt" && bash -c "$check_cmd" ) \
    || { say "refused: check failed on $branch"; exit 1; }

git push -q "$remote" "$tip:refs/heads/main"
say "landed $branch on $remote/main ($(git rev-parse --short "$main")..$(git rev-parse --short "$tip"), fast-forward)"
