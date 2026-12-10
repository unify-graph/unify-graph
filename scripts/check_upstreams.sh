#!/usr/bin/env bash
# Warn when a local branch tracks `origin` (the public GitHub mirror), ticket 33.
# A plain `git push` on such a branch sends raw Forgejo history to GitHub; that
# is how chore/cue-v0.18.0 leaked on 2026-12-09. Warns only, always exits 0.
# Fix with: git branch -u forgejo/<branch> <branch>   (or --unset-upstream)
set -euo pipefail

leaky=$(git for-each-ref --format='%(refname:short) %(upstream:remotename)' refs/heads \
    | awk '$2 == "origin" { print $1 }')
if [ -n "$leaky" ]; then
    echo "warning: these branches track origin (GitHub); a plain 'git push' would send them there:" >&2
    printf '%s\n' "$leaky" | sed 's/^/  /' >&2
    echo "  retarget with: git branch -u forgejo/<branch> <branch>  (or --unset-upstream)" >&2
fi
exit 0
