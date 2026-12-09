# unify-graph tasks

yente_compose := "deploy/yente/compose.yml"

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
