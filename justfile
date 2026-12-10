# unify-graph tasks

yente_compose := "deploy/yente/compose.yml"

# CUE is installed only through mise. Run it via `mise exec --` when mise exists,
# so recipes (and the git hook) work outside a mise-activated shell; CI has no
# mise and uses the cue on PATH.
mx := `command -v mise >/dev/null 2>&1 && echo "mise exec --" || true`

# Validate the CUE model
vet:
    {{mx}} cue vet ./...

# Validate the .kb knowledge-base module (separate CUE module, non-concrete allowed)
kb-vet:
    cd .kb && {{mx}} cue vet -c=false .

# Export CUE to site/data and run the Python analysis (build.sh)
build:
    {{mx}} ./build.sh

# Check the counts quoted in docs/site against the graph
check-counts:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ ! -f scripts/check_counts.py ]; then
        echo "check-counts: scripts/check_counts.py not found" >&2
        exit 1
    fi
    python3 -I scripts/check_counts.py

# Document registry: no two files write conflicting #Document stubs (ticket 28);
# Oversight load-file matching and registration (ticket 27)
docs-test:
    cd scripts && {{mx}} python3 -m unittest test_docs test_oversight_load_file

# GitHub push guard: pre-push hook + shared publish checks, on throwaway repos (ticket 33)
hooks-test:
    cd scripts && {{mx}} python3 -m unittest test_pre_push

# Ticket claims on throwaway repos (ticket 38)
claim-test:
    cd scripts && {{mx}} python3 -m unittest test_claim_ticket

# Ticket tables in docs/tasks/*/README.md match the ticket files; pass --fix to regenerate (ticket 44)
ticket-table *args:
    {{mx}} python3 -I scripts/ticket_table.py {{args}}

ticket-table-test:
    cd scripts && {{mx}} python3 -m unittest test_ticket_table

# Claim a ticket on forgejo/main before starting it; release it if you stop (ticket 38)
claim ticket:
    {{mx}} python3 -I scripts/claim_ticket.py claim {{ticket}}

# File a new ticket: reserves the next number on forgejo/main with a needs-triage stub (ticket 46)
new-ticket slug *args:
    {{mx}} python3 -I scripts/claim_ticket.py new {{slug}} {{args}}

release ticket:
    {{mx}} python3 -I scripts/claim_ticket.py release {{ticket}}

# Forgejo Actions runs (latest first); `just ci-status main`, or `python3 -I scripts/ci_status.py --sha <sha>` to wait on one commit (ticket 43)
ci-status branch="":
    python3 -I scripts/ci_status.py {{branch}}

# Stacking branches onto an integration branch, on throwaway repos (ticket 41)
stack-test:
    cd scripts && {{mx}} python3 -m unittest test_stack

# In a temp worktree: merge, check_counts --fix, `just check`, push to forgejo only, print
# the main fast-forward. Flags: --dry-run (plan only), --main (also fast-forward forgejo/main), --keep.
# Merge BRANCH into ONTO (default integration/<UTC date>) and push it to forgejo (ticket 41)
stack branch *ARGS:
    {{mx}} python3 -I scripts/stack.py {{branch}} {{ARGS}}

# List claimed tickets on forgejo/main
claims:
    {{mx}} python3 -I scripts/claim_ticket.py status

# Schema negatives: bad entity data and bad .kb sources must fail vet (ticket 35)
schema-test:
    cd scripts && {{mx}} python3 -m unittest test_schema

# DOJ OCR corroboration (ADR-013): parquet reader, cache pins, name scan; synthetic data only
doj-ocr-test:
    cd scripts && {{mx}} python3 -m unittest test_doj_ocr

# Shared name matcher: self-test plus the organisation-head-word and honorific guards (ticket 36)
match-test:
    {{mx}} python3 scripts/_match.py --selftest
    cd scripts && {{mx}} python3 -m unittest test_match

# Privacy and secrets scan on throwaway repos, synthetic names and secrets only (ticket 39)
privacy-test:
    cd scripts && {{mx}} python3 -m unittest test_privacy_scan

# Privacy and secrets scan of the working tree: withheld candidate names (needs the
# gitignored .kb/candidates.local.cue; skipped with a note without it), @duck.com
# addresses, token assignments, local .env values. Counts and file:line only (ticket 39)
privacy-check:
    python3 -I scripts/privacy_scan.py tree

# Same scan over staged content (pre-commit, via check-fast)
privacy-staged:
    python3 -I scripts/privacy_scan.py staged

# Shared cache root helper (ticket 42): path resolution, migration, status; temp dirs only
cache-test:
    cd scripts && {{mx}} python3 -m unittest test_cache

# Move this worktree's .cache/ into the shared root $UNIFY_CACHE_DIR (default
# ~/.cache/unify-graph, mode 700) and link .cache to it. Idempotent; byte-identical
# duplicates are dropped, differing files kept under conflicts/. Prints paths only.
cache-link:
    python3 -I scripts/_cache.py link

# List each shared cache: size, file count, newest file date (UTC), pin check
cache-status:
    python3 -I scripts/_cache.py status

# Warn (never fail) when a local branch's upstream is origin (GitHub)
upstream-check:
    bash scripts/check_upstreams.sh

# Everything CI runs: vet, kb-vet, ticket-table, build, check-counts, docs-test, schema-test, hooks-test, claim-test, stack-test, ticket-table-test, doj-ocr-test, match-test, privacy-test, cache-test, upstream-check, privacy-check
check: vet kb-vet ticket-table build check-counts docs-test schema-test hooks-test claim-test stack-test ticket-table-test doj-ocr-test match-test privacy-test cache-test upstream-check privacy-check

# Fast checks for the pre-commit hook (CUE vet, ticket table, privacy scan of staged content)
check-fast: vet kb-vet ticket-table privacy-staged

# Use the tracked hooks in scripts/hooks (pre-commit runs check-fast; pre-push guards GitHub)
install-hooks: upstream-check
    git config core.hooksPath scripts/hooks

# Build the public GitHub copy of Forgejo main, then print the push command.
# All history is rewritten: private outreach drafts and notes (docs/*outreach*) removed,
# authors mapped to the project identity, private paths and session links
# scrubbed. The rules live outside the repo, because they name what they hide:
#   ${UNIFY_PUBLISH_RULES:-~/.config/unify-graph/publish}/{mailmap,replace-text.txt,replace-message.txt}
# Needs git-filter-repo (`pipx install git-filter-repo`). Pushing is left to a
# human: the rewritten history needs --force on origin.
publish-github ref="refs/remotes/forgejo/main":
    #!/usr/bin/env bash
    set -euo pipefail
    command -v git-filter-repo >/dev/null || { echo "publish-github: install git-filter-repo first" >&2; exit 1; }
    rules="${UNIFY_PUBLISH_RULES:-${XDG_CONFIG_HOME:-$HOME/.config}/unify-graph/publish}"
    for f in mailmap replace-text.txt replace-message.txt; do
        [ -f "$rules/$f" ] || { echo "publish-github: missing $rules/$f" >&2; exit 1; }
    done
    src="{{justfile_directory()}}"
    git -C "$src" fetch -q forgejo
    out=$(mktemp -d -t unify-graph-publish-XXXXXX)
    git init -q --initial-branch=unborn "$out"
    cd "$out"
    git fetch -q "$src" "+{{ref}}:refs/heads/main"
    git checkout -q main
    git filter-repo --force --quiet --invert-paths --path-glob 'docs/*outreach*' \
        --mailmap "$rules/mailmap" \
        --replace-text "$rules/replace-text.txt" \
        --replace-message "$rules/replace-message.txt"
    # Verify with the checks the pre-push hook runs (scripts/publish_verify.sh);
    # counts only, never the private strings themselves.
    UNIFY_PUBLISH_RULES="$rules" bash "$src/scripts/publish_verify.sh" main \
        || { echo "publish-github: not safe to publish; inspect $out" >&2; exit 1; }
    # The push below then goes through the same guard.
    git config core.hooksPath "$src/scripts/hooks"
    git remote add origin "$(git -C "$src" remote get-url origin)"
    echo "Cleaned copy: $out (main = $(git rev-parse --short main), $(git rev-list --count main) commits)"
    echo "Review it, then publish with:"
    echo "  git -C $out push --force origin main"

# Start self-hosted OpenSanctions yente (ES 9 + yente, civic manifest)
yente-up:
    podman-compose -f {{yente_compose}} up -d

# Stop yente (keeps the index volume)
yente-down:
    podman-compose -f {{yente_compose}} down

# Show yente indexing progress
yente-logs:
    podman logs --tail 30 -f yente-app

# Exit 0 once yente has finished indexing and can answer /match
yente-ready:
    curl -sf -o /dev/null http://localhost:8000/readyz && echo ready

# Re-run OpenSanctions reconciliation (needs yente-ready); decisions live in reconcile_review.cue
opensanctions: yente-ready
    .venv/bin/python3 scripts/opensanctions_reconcile.py

# Re-run Wikidata reconciliation (searches wikidata.org; hits go to the review queue)
wikidata:
    .venv/bin/python3 scripts/wikidata_reconcile.py

# Epstein Exposed overlay from the cached v2 persons CSV (--refresh, --stdout, --dry-run)
exposed *ARGS:
    python3 -I scripts/epstein_exposed_sweep.py {{ARGS}}

# Local names file (ticket 40, docs/agents/local-names-file.md): one canonical copy
# at $UNIFY_STATE_DIR/candidates.local.cue (default a private directory outside the repo/),
# linked into each worktree's .kb. Prints paths only, never contents.
# Link .kb/candidates.local.cue to the canonical file (run once per worktree)
names-link:
    #!/usr/bin/env bash
    set -euo pipefail
    state="${UNIFY_STATE_DIR:-$HOME/.local/state/unify-graph}"
    canon="$state/candidates.local.cue"
    link="{{justfile_directory()}}/.kb/candidates.local.cue"
    ts=$(date -u +%Y%m%dT%H%M%SZ)
    if [ -f "$link" ] && [ ! -L "$link" ]; then
        if [ ! -e "$canon" ]; then
            mkdir -p "$state" && chmod 700 "$state"
            mv "$link" "$canon"
            echo "names-link: no canonical file yet; adopted this worktree's copy as $canon"
        elif cmp -s "$link" "$canon"; then
            rm "$link"
        else
            mkdir -p "$state/names-backups" && chmod 700 "$state" "$state/names-backups"
            bak="$state/names-backups/candidates.local.$ts-worktree.cue"
            mv "$link" "$bak"
            echo "names-link: this worktree's copy differed from $canon; moved it to $bak"
        fi
    fi
    if [ ! -e "$canon" ]; then
        [ -L "$link" ] && rm "$link"
        echo "names-link: $canon not found (set UNIFY_STATE_DIR?); .kb vets without names" >&2
        exit 0
    fi
    ln -sfn "$canon" "$link"
    echo "names-link: $link -> $canon"

# Back up the canonical names file now and print the restore command
names-backup:
    #!/usr/bin/env bash
    set -euo pipefail
    state="${UNIFY_STATE_DIR:-$HOME/.local/state/unify-graph}"
    canon="$state/candidates.local.cue"
    [ -f "$canon" ] || { echo "names-backup: $canon not found" >&2; exit 1; }
    mkdir -p "$state/names-backups" && chmod 700 "$state" "$state/names-backups"
    bak="$state/names-backups/candidates.local.$(date -u +%Y%m%dT%H%M%SZ).cue"
    cp -p "$canon" "$bak"
    echo "names-backup: $bak"
    echo "Restore with: cp '$bak' '$canon'   (the sweep also backs up before every write)"

# Candidate sweep (ticket 17, ADR-011): Exposed + rhowardstone + held document text (+ DugganUSA with --duggan) -> .kb/candidates.cue
candidates *ARGS:
    python3 -I scripts/candidate_sweep.py {{ARGS}}

# Unit tests for the reconcile review policy
reconcile-test:
    cd scripts && python3 -m unittest test_reconcile_common
    python3 scripts/_match.py --selftest

# SEC EDGAR CIK overlay (writes sec_ids.cue). The SEC User-Agent comes only from
# SEC_USER_AGENT in a local env file outside the repo (mode 600, outside the repo).
sec *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    env_file="$HOME/.config/unify-graph/sec.env"
    if [ ! -r "$env_file" ]; then
        echo "sec: $env_file not found; create it with SEC_USER_AGENT=\"Name contact\"" >&2
        exit 1
    fi
    set -a; . "$env_file"; set +a
    if [ -z "${SEC_USER_AGENT:-}" ]; then
        echo "sec: SEC_USER_AGENT is not set in $env_file" >&2
        exit 1
    fi
    python3 -I scripts/sec_edgar.py {{ARGS}}

# The token comes only from COURTLISTENER_TOKEN in a local env file outside the repo
# (mode 600, outside the repo). Responses are cached in .cache/courtlistener/.
# CourtListener re-sweep (SRC-011/013/014; writes courtlistener_{ids,documents,evidence}.cue)
courtlistener *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    env_file="$HOME/.config/unify-graph/courtlistener.env"
    if [ ! -r "$env_file" ]; then
        echo "courtlistener: $env_file not found; create it (chmod 600) with COURTLISTENER_TOKEN=<token>" >&2
        exit 1
    fi
    set -a; . "$env_file"; set +a
    if [ -z "${COURTLISTENER_TOKEN:-}" ]; then
        echo "courtlistener: COURTLISTENER_TOKEN is not set in $env_file" >&2
        exit 1
    fi
    python3 -I scripts/courtlistener_sweep.py {{ARGS}}
