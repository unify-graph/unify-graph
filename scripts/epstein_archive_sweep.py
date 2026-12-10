#!/usr/bin/env python3
"""Epstein Document Archive entity reconciliation.

Downloads the entity CSV from epsteininvestigation.org and matches against
the graph entities on name + aliases (scripts/_match.py), emitting a CUE overlay file with archive IDs.

Usage:
  python3 scripts/epstein_archive_sweep.py > epstein_archive_ids.cue   # emit the overlay
  python3 scripts/epstein_archive_sweep.py --dry-run    # preview matches only

Source: https://www.epsteininvestigation.org/api/download/entities
  The site was retired in late May 2026 and every /api/* path now redirects
  to its homepage. The data did not move anywhere. This script reads a
  frozen Wayback Machine capture from 2026-02-15 instead; that snapshot will
  not change. See docs/epstein-primary-sources-2026-research.md.
"""
import csv
import gzip
import io
import pathlib
import subprocess
import sys
import urllib.error
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _match  # noqa: E402

LIVE_URL = "https://www.epsteininvestigation.org/api/download/entities"  # retired 2026-05
ARCHIVE_URL = f"https://web.archive.org/web/20260215114518id_/{LIVE_URL}"
UA = "unify-graph/1.0 (Epstein network research)"


def load_graph_nodes():
    """Load entities (name + aliases) live from CUE."""
    try:
        return _match.load_entities()
    except subprocess.CalledProcessError as e:
        print(f"ERROR: cue export failed: {e.stderr.strip()}", file=sys.stderr)
        sys.exit(1)


def download_archive_csv():
    """Download entity CSV from Epstein Document Archive."""
    try:
        req = urllib.request.Request(ARCHIVE_URL, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=30) as resp:
            body = resp.read()
            if body[:2] == b"\x1f\x8b":  # the Wayback capture is stored gzipped
                body = gzip.decompress(body)
            return body.decode("utf-8", errors="replace")
    except urllib.error.HTTPError as e:
        print(f"ERROR: Archive API returned HTTP {e.code}: {e.reason}",
              file=sys.stderr)
        sys.exit(1)
    except urllib.error.URLError as e:
        print(f"ERROR: Cannot reach archive API: {e.reason}", file=sys.stderr)
        print("  The site may be down. Try again later.", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"ERROR: Download failed: {e}", file=sys.stderr)
        sys.exit(1)


def parse_archive_csv(raw_csv):
    """Parse archive CSV into list of dicts.

    Expected columns vary, but we look for an ID column and a name column.
    Returns list of {id, name, doc_count (if available), ...}.
    """
    reader = csv.DictReader(io.StringIO(raw_csv))
    rows = []
    for row in reader:
        # Normalize field names to lowercase
        norm = {k.strip().lower(): v.strip() for k, v in row.items() if k}
        entry = {}

        # Find ID field
        for key in ("id", "entity_id", "entityid"):
            if key in norm:
                entry["id"] = norm[key]
                break
        if "id" not in entry:
            # Fall back to first column
            first_key = list(row.keys())[0].strip().lower() if row else None
            if first_key:
                entry["id"] = row[list(row.keys())[0]].strip()

        # Find name field
        for key in ("name", "entity_name", "entityname", "full_name"):
            if key in norm:
                entry["name"] = norm[key]
                break
        if "name" not in entry:
            # If no name column found, skip
            continue

        # Find document count if available
        for key in ("doc_count", "document_count", "documents", "count", "docs"):
            if key in norm:
                try:
                    entry["doc_count"] = int(norm[key])
                except (ValueError, TypeError):
                    entry["doc_count"] = 0
                break

        if entry.get("name"):
            rows.append(entry)

    return rows


def match_entities(graph_nodes, archive_entries):
    """Match graph entities (name + aliases) against archive entries with the
    shared matcher (scripts/_match.py); ties are left unmatched.

    Returns:
      matches: dict of {entity_id: {archive_id, archive_name, method, score}}
      unmatched_graph: list of (entity_id, name) with no match
      unmatched_archive: list of archive entries with no match
    """
    matcher = _match.Matcher(archive_entries, lambda e: [e["name"]],
                             ident=lambda e: e.get("id") or e["name"])
    res = matcher.match_entities(graph_nodes)
    matches = {}
    for eid, m in res.matches.items():
        ae = m.record
        matches[eid] = {
            "archive_id": ae.get("id", ""),
            "archive_name": ae["name"],
            "method": m.method,
            "score": round(m.score, 3),
            "doc_count": ae.get("doc_count"),
        }
    matched = {id(m.record) for m in res.matches.values()}
    unmatched_graph = [(eid, graph_nodes[eid]["name"]) for eid in res.unmatched]
    unmatched_archive = [e for e in archive_entries if id(e) not in matched]
    return matches, unmatched_graph, unmatched_archive


def emit_cue(matches):
    """Print CUE overlay to stdout."""
    print("// GENERATED by scripts/epstein_archive_sweep.py; do not edit by hand.")
    print("// Epstein Document Archive entity IDs.")
    print(f"// Source: {LIVE_URL} (retired 2026-05)")
    print(f"// Read from the frozen Wayback capture: {ARCHIVE_URL}")
    print("package creeps")
    print()
    print("entities: {")
    for eid in sorted(matches.keys()):
        m = matches[eid]
        aid = m["archive_id"]
        if not aid:
            continue
        method_note = ""
        if m["method"] == "fuzzy":
            method_note = f'  // fuzzy {m["score"]:.0%} -> {m["archive_name"]}'
        elif m["method"] == "alias":
            method_note = f'  // alias -> {m["archive_name"]}'
        print(f'\t{eid}: external_ids: epstein_archive: "{aid}"{method_note}')
    print("}")


def print_summary(matches, unmatched_graph, unmatched_archive):
    """Print reconciliation summary to stderr."""
    exact = sum(1 for m in matches.values() if m["method"] == "exact")
    alias = sum(1 for m in matches.values() if m["method"] == "alias")
    fuzzy = sum(1 for m in matches.values() if m["method"] == "fuzzy")

    print(f"\n--- Epstein Archive Reconciliation ---", file=sys.stderr)
    print(f"Matched:   {len(matches)} ({exact} exact, {alias} alias, {fuzzy} fuzzy)",
          file=sys.stderr)
    print(f"Unmatched: {len(unmatched_graph)} graph entities",
          file=sys.stderr)
    print(f"Archive entities not in graph: {len(unmatched_archive)}",
          file=sys.stderr)

    if unmatched_graph:
        # Sort by name; if we have doc_count data from archive near-misses,
        # show that too
        print(f"\nUnmatched graph entities ({len(unmatched_graph)}):",
              file=sys.stderr)
        for eid, name in unmatched_graph[:10]:
            print(f"  {eid:<30} {name}", file=sys.stderr)
        if len(unmatched_graph) > 10:
            print(f"  ... and {len(unmatched_graph) - 10} more",
                  file=sys.stderr)

    # Top archive entities by doc_count not matched to graph
    archive_with_docs = [e for e in unmatched_archive
                         if e.get("doc_count", 0) > 0]
    if archive_with_docs:
        archive_with_docs.sort(key=lambda x: x.get("doc_count", 0),
                               reverse=True)
        print(f"\nTop unmatched archive entities by document count:",
              file=sys.stderr)
        for e in archive_with_docs[:10]:
            print(f"  {e['name']:<40} {e.get('doc_count', '?'):>6} docs",
                  file=sys.stderr)

    if matches:
        print(f"\nFuzzy matches (review for accuracy):", file=sys.stderr)
        for eid in sorted(matches):
            m = matches[eid]
            if m["method"] == "fuzzy":
                print(f"  {eid:<30} -> {m['archive_name']:<30} "
                      f"({m['score']:.0%})", file=sys.stderr)


def main():
    dry_run = "--dry-run" in sys.argv

    # Step 1: load graph entities
    print("Loading graph entities from CUE...", file=sys.stderr)
    graph_nodes = load_graph_nodes()
    print(f"  {len(graph_nodes)} entities loaded", file=sys.stderr)

    # Step 2: download archive CSV
    print("Downloading archive entity CSV...", file=sys.stderr)
    raw_csv = download_archive_csv()
    archive_entries = parse_archive_csv(raw_csv)
    print(f"  {len(archive_entries)} archive entities parsed", file=sys.stderr)

    if not archive_entries:
        print("ERROR: No entities parsed from CSV. Format may have changed.",
              file=sys.stderr)
        print("First 500 chars of response:", file=sys.stderr)
        print(raw_csv[:500], file=sys.stderr)
        sys.exit(1)

    # Step 3: match
    print("Matching entities...", file=sys.stderr)
    matches, unmatched_graph, unmatched_archive = match_entities(
        graph_nodes, archive_entries
    )

    # Step 4: summary (always to stderr)
    print_summary(matches, unmatched_graph, unmatched_archive)

    # Step 5: emit CUE (unless dry run)
    if dry_run:
        print("\n--dry-run: skipping CUE output", file=sys.stderr)
    else:
        emit_cue(matches)


if __name__ == "__main__":
    main()
