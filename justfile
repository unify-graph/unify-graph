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

# Use the tracked hooks in scripts/hooks (pre-commit runs check-fast)
install-hooks:
    git config core.hooksPath scripts/hooks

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

# Unit tests for the reconcile review policy
reconcile-test:
    cd scripts && python3 -m unittest test_reconcile_common
    python3 scripts/_match.py --selftest
