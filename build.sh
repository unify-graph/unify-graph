#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "Validating CUE model..."
cue vet ./...

mkdir -p site/data

echo "Exporting graph data..."
cue export -e graph ./... > site/data/graph.json

echo "Exporting analysis..."
cue export -e analysis ./... > site/data/analysis.json

echo "Exporting insights..."
cue export -e insights ./... > site/data/insights.json

echo "Exporting report..."
cue export -e report ./... > site/data/report.json

echo "Exporting entities..."
cue export -e entities ./... > site/data/entities.json

echo "Exporting flows..."
cue export -e flows ./... > site/data/flows.json

echo "Exporting documents..."
cue export -e documents ./... > site/data/documents.json

echo "Exporting linked data (Schema.org JSON-LD)..."
cue export -e linked_data ./... > site/data/linked_data.jsonld

echo "Running NetworkX analysis..."
if [ -d ".venv" ]; then
  .venv/bin/python3 scripts/analyze.py
  echo "Generating TOON export..."
  .venv/bin/python3 scripts/toon_export.py
  echo "Generating FtM export..."
  .venv/bin/python3 scripts/ftm_export.py
else
  echo "Warning: .venv not found, skipping NetworkX analysis, TOON, and FtM export"
  echo "Run: just setup (shared venv, ticket 59)"
fi

# Copy pre-computed enrichment data (not regenerated on every build).
# propublica_enriched.json (shared cache) is internal only and never published:
# ProPublica's Data Terms forbid stand-alone redistribution (SRC-024).
# Remove any copy an older build left in site/data.
# irs990_summary.json (scripts/irs990_sweep.py) is built from the IRS's own
# e-file XML (SRC-025) and published; check_site_data.py enforces its allowlist.
rm -f site/data/propublica_enriched.json
for f in scripts/wikidata_enriched.json scripts/irs990_summary.json; do
  if [ -f "$f" ]; then
    cp "$f" "site/data/$(basename "$f")"
    echo "Copied $f → site/data/"
  fi
done

# One static, noindex page per entity (site/entity/, build output).
echo "Writing entity pages..."
PY=python3
[ -x .venv/bin/python3 ] && PY=.venv/bin/python3
"$PY" -I scripts/entity_pages.py

echo ""
echo "Build complete. Data files in site/data/"
echo "Serve with: python3 -m http.server -d site 8080"
echo "Then open: http://localhost:8080"
