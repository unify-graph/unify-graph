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
# Also runs scripts/privacy_scan.py rev <rev> (ticket 39) and, when the rules dir
# has private-terms.txt, scripts/private_terms.py over the tip tree (ticket 73).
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
# Never-published paths (tickets 80, 83): scripts/never_published.txt, generated from
# never_publish in .kb/sources.cue. Read from this script's own checkout.
never="$(dirname "${BASH_SOURCE[0]}")/never_published.txt"
[ -f "$never" ] || { say "missing $never"; exit 1; }
mapfile -t paths < <(grep -v '^#' "$never" | grep -v '^$')
if [ "${#paths[@]}" -gt 0 ]; then
    n=$(git log --format=%h "$rev" -- "${paths[@]}" | wc -l)
    [ "$n" -eq 0 ] || { say "$n commits touch never-published paths (scripts/never_published.txt)"; fail=1; }
fi

# Identities: every author/committer email must be a canonical (left-hand) mailmap email.
# Comments (#...) are dropped first, so an email in a comment is not allowed.
allowed=$(sed 's/#.*//' "$rules/mailmap" | grep -o '^[^<]*<[^>]*>' | grep -o '<[^>]*>' | tr -d '<>' | sort -u || true)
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
# Matched the way git-filter-repo reads them: literal:/glob:/regex: (Python re)
# over the whole text, so multi-line patterns and \d-style escapes behave as in
# the rewrite. An invalid regex counts as a failure, never as "no match".
python3 -I - "$hist" "$rules" <<'PY' || fail=1
import fnmatch, re, sys
hist = open(sys.argv[1], "rb").read()
bad = 0
for name in ("replace-text.txt", "replace-message.txt"):
    with open(f"{sys.argv[2]}/{name}", "rb") as f:
        lines = f.read().splitlines()
    for i, line in enumerate(lines, 1):
        if not line:
            continue
        lhs = line.split(b"==>", 1)[0]
        try:
            if lhs.startswith(b"regex:"):
                pat = re.compile(lhs[6:], re.M)   # ^/$ at line ends, as grep did
            elif lhs.startswith(b"glob:"):
                g = fnmatch.translate(lhs[5:].decode("utf-8", "surrogateescape"))
                g = g.removeprefix("(?s:").removesuffix(r")\Z")
                pat = re.compile(g.encode("utf-8", "surrogateescape"), re.S | re.M)
            else:
                pat = re.compile(re.escape(lhs.removeprefix(b"literal:")))
        except re.error:
            print(f"publish-verify: {name} rule {i} is not a valid pattern", file=sys.stderr)
            bad = 1
            continue
        n = sum(1 for _ in pat.finditer(hist))
        if n:
            print(f"publish-verify: {name} rule {i} matches {n} times", file=sys.stderr)
            bad = 1
sys.exit(bad)
PY

# Privacy and secrets scan (ticket 39) over every blob and commit message:
# withheld candidate names (resolved from this script's repo .kb; skipped with a
# note without the local names file), @duck.com addresses, token assignments,
# values from the local .env files, a committed candidates.local.cue.
python3 -I "$(dirname "${BASH_SOURCE[0]}")/privacy_scan.py" rev "$rev" || fail=1

# Private wording (ticket 73): no file in the tree of <rev> may contain a term from
# $rules/private-terms.txt (substring, or re: Python regex; case-insensitive).
# Tip tree only: history is covered by the replace rules and the privacy scan above.
# Reports file:line and a count, never the term or the line. Without the file it
# prints a note and skips, so setups without a wordlist keep working.
python3 -I "$(dirname "${BASH_SOURCE[0]}")/private_terms.py" "$rev" "$rules" || fail=1

exit "$fail"
