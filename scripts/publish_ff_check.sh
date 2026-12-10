#!/usr/bin/env bash
# Does a publish copy fast-forward the published main? (ticket 86)
#
# Usage: scripts/publish_ff_check.sh    (run inside the publish copy)
#
# Fetches main from the `origin` remote and compares it with the local main.
#   - origin has no main yet (first publish), or the copy's main descends from
#     it: prints a lease-based push line and exits 0;
#   - otherwise the push would rewrite published history: prints
#     "REWRITES PUBLISHED HISTORY: needs maintainer OK" and the number of
#     published commits that would become unreachable, and exits 1.
# Exit 2 when origin cannot be read. `just publish-github` runs this last.
set -euo pipefail

say() { echo "publish-ff-check: $*" >&2; }
copy=$(pwd)

rc=0
heads=$(git ls-remote --exit-code origin refs/heads/main) || rc=$?
case $rc in
  0) ;;
  2) # No main on origin: first publish. The empty lease requires it still absent.
     echo "First publish (origin has no main). Publish with:"
     echo "  git -C $copy push --force-with-lease=main: origin main"
     exit 0 ;;
  *) say "could not read main from origin"; exit 2 ;;
esac
[ -n "$heads" ] || { say "could not read main from origin"; exit 2; }

git fetch -q origin +refs/heads/main:refs/remotes/origin/main \
    || { say "could not fetch main from origin"; exit 2; }
published=$(git rev-parse refs/remotes/origin/main)

if git merge-base --is-ancestor "$published" main; then
    echo "Fast-forwards the published main ($(git rev-list --count "$published..main") new commits). Publish with:"
    echo "  git -C $copy push --force-with-lease=main:$published origin main"
    exit 0
fi

lost=$(git rev-list --count "$published" --not main)
echo "REWRITES PUBLISHED HISTORY: needs maintainer OK" >&2
echo "  $lost currently published commits would become unreachable from main." >&2
echo "  The copy stays at $copy for inspection. Push it only with the maintainer's" >&2
echo "  explicit approval; see docs/agents/github-publish.md." >&2
exit 1
