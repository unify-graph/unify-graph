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

# Everything CI runs: vet, kb-vet, build, check-counts
check: vet kb-vet build check-counts

# Fast checks for the pre-commit hook
check-fast: vet kb-vet

# Use the tracked hooks in scripts/hooks (pre-commit runs check-fast; pre-push guards GitHub)
install-hooks:
    git config core.hooksPath scripts/hooks

# Build a copy of main for the public GitHub mirror with private drafts
# (docs/*outreach-draft*.md) removed from all history, then print the push
# command. Needs git-filter-repo (e.g. `uv tool install git-filter-repo`).
# Pushing is left to a human: the rewritten history needs --force on origin.
publish-github:
    #!/usr/bin/env bash
    set -euo pipefail
    command -v git-filter-repo >/dev/null || { echo "publish-github: install git-filter-repo first" >&2; exit 1; }
    out=$(mktemp -d -t unify-graph-publish-XXXXXX)
    git clone -q --no-local --single-branch --branch main . "$out"
    cd "$out"
    git filter-repo --force --invert-paths --path-glob 'docs/*outreach-draft*.md'
    if git log --all --format=%h -- 'docs/*outreach-draft*.md' | grep -q .; then
        echo "publish-github: drafts still present in $out; not publishing" >&2; exit 1
    fi
    git remote add origin "$(git -C "{{justfile_directory()}}" remote get-url origin)"
    echo "Cleaned copy: $out (main = $(git rev-parse --short main))"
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
