#!/usr/bin/env python3
"""Match unify-graph entities against the Epstein Exposed v2 persons export.

SRC-003 (ADR-008). Reads the anonymous CSV export
https://epsteinexposed.com/api/v2/export/persons (one request returns every
person), matches the graph's entities on name + aliases with the shared
matcher (scripts/_match.py: exact, alias, then fuzzy; ties are ambiguous,
never matched), and writes the overlay epstein_exposed_ids.cue.

Cache (gitignored, untrusted data):
  .cache/exposed/persons-YYYY-MM-DD.csv     the export, named by UTC fetch date
  .cache/exposed/persons-YYYY-MM-DD.json    provenance: URL, fetch time, rows,
                                            sha256, rate-limit headers
The newest cached CSV is reused; the network is hit only with --refresh or
when there is no cache, so a run makes at most one request (the anonymous
limit is 100 requests/hour per IP).

Ticket 17 (candidate sweep) gets the full person list from:
  from epstein_exposed_sweep import load_persons
  persons, meta = load_persons()    # list of dicts, aliases as a list,
                                    # counts as ints; meta = provenance dict

Keep-existing policy (as the other sweeps): an ID already in
epstein_exposed_ids.cue is kept when the new match differs, when the entity
no longer matches or ties, and even when its slug is missing from the export.
Every such case is reported on stderr for review; nothing is dropped silently.

Usage:
  python3 -I scripts/epstein_exposed_sweep.py             # write the overlay
  python3 -I scripts/epstein_exposed_sweep.py --stdout    # print it instead
  python3 -I scripts/epstein_exposed_sweep.py --dry-run   # report only
  python3 -I scripts/epstein_exposed_sweep.py --refresh   # re-download first
  python3 -I scripts/epstein_exposed_sweep.py --no-source-aliases
"""
import argparse
import csv
import hashlib
import json
import pathlib
import re
import subprocess
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _cache  # noqa: E402
import _match  # noqa: E402

URL = "https://epsteinexposed.com/api/v2/export/persons"
SOURCE = "SRC-003 Epstein Exposed persons export"
UA = "Mozilla/5.0 (X11; Linux x86_64) unify-graph-exposed-sweep/2.0"
REPO = pathlib.Path(__file__).resolve().parent.parent
CACHE = _cache.cache_dir("exposed")
OVERLAY = REPO / "epstein_exposed_ids.cue"
SLUG_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9-]*$")
EXISTING_RE = re.compile(r'^\t(\w+): external_ids: epstein_exposed: "([^"]+)"', re.M)
INT_FIELDS = ("document_count", "flight_count", "connection_count", "email_count")


# ── fetch + cache ────────────────────────────────────────────────

def latest_cache():
    """Path of the newest cached export, or None."""
    found = sorted(CACHE.glob("persons-????-??-??.csv"))
    return found[-1] if found else None


def fetch():
    """Download the export once into the cache. Returns the CSV path."""
    CACHE.mkdir(parents=True, exist_ok=True)
    now = datetime.now(timezone.utc)
    req = urllib.request.Request(URL, headers={"User-Agent": UA, "Accept": "text/csv"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read()
            headers = {k.lower(): v for k, v in resp.headers.items()}
    except urllib.error.HTTPError as e:
        sys.exit(f"ERROR: {URL}: HTTP {e.code} {e.reason}")
    except urllib.error.URLError as e:
        sys.exit(f"ERROR: {URL}: {e.reason}")
    if not headers.get("content-type", "").startswith("text/csv"):
        sys.exit(f"ERROR: expected text/csv, got {headers.get('content-type')!r}")
    path = CACHE / f"persons-{now:%Y-%m-%d}.csv"
    path.write_bytes(body)
    meta = {
        "source": "SRC-003",
        "url": URL,
        "fetched_at": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "sha256": hashlib.sha256(body).hexdigest(),
        "bytes": len(body),
        "rows": len(_read_rows(path)),
        "ratelimit": {k: headers[k] for k in headers if k.startswith("x-ratelimit")},
    }
    path.with_suffix(".json").write_text(json.dumps(meta, indent=2) + "\n")
    print(f"Fetched {meta['rows']} rows -> {_cache.display(path)} "
          f"(rate limit remaining {meta['ratelimit'].get('x-ratelimit-remaining', '?')})",
          file=sys.stderr)
    return path


def _read_rows(path):
    with open(path, newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def _to_int(v):
    try:
        return int(v)
    except (TypeError, ValueError):
        return 0


def load_persons(refresh=False, path=None):
    """Return (persons, meta) from the cached v2 export (fetch if needed).

    persons: list of dicts with the CSV columns; `aliases` is a list of
    strings, the *_count columns are ints, `black_book_entry` is a bool.
    meta: provenance dict (source, url, fetched_at, sha256, rows).
    """
    if path is None:
        path = latest_cache()
        if refresh or path is None:
            path = fetch()
    path = pathlib.Path(path)
    rows = _read_rows(path)
    meta_path = path.with_suffix(".json")
    if meta_path.exists():
        meta = json.loads(meta_path.read_text())
    else:  # a CSV given by hand: provenance from the file itself
        data = path.read_bytes()
        meta = {"source": "SRC-003", "url": URL, "sha256": hashlib.sha256(data).hexdigest(),
                "fetched_at": datetime.fromtimestamp(path.stat().st_mtime, timezone.utc)
                .strftime("%Y-%m-%dT%H:%M:%SZ") + " (file mtime)"}
    meta["rows"] = len(rows)
    meta["path"] = str(path)

    persons, seen = [], set()
    for r in rows:
        slug = (r.get("slug") or "").strip()
        if not SLUG_RE.match(slug):
            print(f"  WARNING: skipped row with unsafe slug {slug!r}", file=sys.stderr)
            continue
        if slug in seen:
            sys.exit(f"ERROR: duplicate slug {slug!r} in {path}")
        seen.add(slug)
        p = dict(r)
        p["slug"] = slug
        p["aliases"] = [a.strip() for a in (r.get("aliases") or "").split(";") if a.strip()]
        p["black_book_entry"] = (r.get("black_book_entry") or "").lower() == "true"
        for k in INT_FIELDS:
            p[k] = _to_int(r.get(k))
        persons.append(p)
    return persons, meta


# ── matching ─────────────────────────────────────────────────────

def load_entities():
    try:
        return _match.load_entities()
    except FileNotFoundError:
        sys.exit("ERROR: 'cue' not found. Is CUE installed?")
    except subprocess.CalledProcessError as e:
        sys.exit(f"ERROR: cue export failed:\n{e.stderr}")


def match(entities, persons, source_aliases=True):
    """Shared matcher on entity name + aliases vs export name (+ aliases)."""
    names_of = ((lambda p: [p["name"]] + p["aliases"]) if source_aliases
                else (lambda p: [p["name"]]))
    return _match.Matcher(persons, names_of, ident=lambda p: p["slug"]).match_entities(entities)


def existing_ids():
    if not OVERLAY.exists():
        return {}
    return dict(EXISTING_RE.findall(OVERLAY.read_text()))


def clean(s):
    """Source text for a // comment: no control chars, no newlines, no quotes."""
    return re.sub(r"[\x00-\x1f\x7f\"\\]", " ", s or "").strip()[:80]


def match_note(entity, m):
    """Comment saying how a non-trivial match was made ("" for name = name)."""
    if m.method == "fuzzy":
        return f'fuzzy {m.score:.2f}: "{clean(m.source_name)}"'
    parts = []
    if m.entity_name != entity["name"]:
        parts.append(f'our alias "{clean(m.entity_name)}"')
    if m.source_name != m.record["name"]:
        parts.append(f'export alias of "{clean(m.record["name"])}"')
    elif parts:
        parts.append(f'export name "{clean(m.record["name"])}"')
    return "; ".join(parts)


def reconcile(entities, result, persons, existing):
    """Merge new matches with existing IDs. Returns (rows, report)."""
    by_slug = {p["slug"]: p for p in persons}
    rows, report = {}, []
    for eid in sorted(set(result.matches) | set(existing)):
        if eid not in entities:
            report.append(f"DROPPED {eid}: entity no longer in the graph (was {existing[eid]})")
            continue
        m = result.matches.get(eid)
        old = existing.get(eid)
        if m and (old is None or m.record["slug"] == old):
            rows[eid] = (m.record["slug"], match_note(entities[eid], m))
            if old is None:
                report.append(f"NEW {eid} -> {m.record['slug']} [{m.method} {m.score:.2f}]")
            continue
        # An existing ID that this run did not confirm: keep it, say why.
        if old not in by_slug:
            why = "slug not in v2 export"
        elif m:
            why = f"v2 now matches {m.record['slug']} [{m.method}]; kept the reviewed ID"
        elif eid in result.ambiguous:
            why = f"v2 tie {result.ambiguous[eid]}"
        else:
            why = "no v2 match"
        rows[eid] = (old, f"kept: {clean(why)}")
        report.append(f"KEPT {eid} -> {old}: {why}")
    return rows, report


def kept_count(report):
    return sum(1 for line in report if line.startswith("KEPT "))


def render(rows, meta, counts):
    head = [
        "// GENERATED by scripts/epstein_exposed_sweep.py; do not edit by hand.",
        f"// Source: {SOURCE} ({URL})",
        f"// Retrieved {meta['fetched_at']}; {meta['rows']} rows; CSV sha256 {meta['sha256']}",
        f"// {len(rows)} IDs: {counts}. Existing IDs are kept (see script docstring).",
        "package creeps",
        "",
        "entities: {",
    ]
    body = []
    for eid in sorted(rows):
        slug, note = rows[eid]
        line = f"\t{eid}: external_ids: epstein_exposed: {json.dumps(slug)}"
        body.append(line + (f"  // {note}" if note else ""))
    return "\n".join(head + body + ["}", ""])


def summary(entities, result, persons, rows):
    err = sys.stderr
    by = {k: sum(1 for m in result.matches.values() if m.method == k)
          for k in ("exact", "alias", "fuzzy")}
    print(f"\n--- Summary ---\nMatched this run: {len(result.matches)}/{len(entities)} "
          f"(exact {by['exact']}, alias {by['alias']}, fuzzy {by['fuzzy']}); "
          f"overlay IDs: {len(rows)}", file=err)
    unmatched = sorted(set(entities) - set(rows))
    if unmatched:
        print("\nNo ID:", file=err)
        for eid in unmatched:
            amb = f"  AMBIGUOUS: {result.ambiguous[eid]}" if eid in result.ambiguous else ""
            print(f"  - {eid} ({entities[eid]['name']}){amb}", file=err)
    have = {s for s, _ in rows.values()}
    untracked = sorted((p for p in persons if p["slug"] not in have),
                       key=lambda p: p["document_count"] + p["flight_count"], reverse=True)
    print("\nTop 10 export persons NOT in unify-graph:", file=err)
    for p in untracked[:10]:
        print(f"  {clean(p['name']):<40} docs={p['document_count']:<6} "
              f"flights={p['flight_count']:<5} ({clean(p['category'])})", file=err)
    return by


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--stdout", action="store_true", help="print the overlay instead of writing it")
    ap.add_argument("--dry-run", action="store_true", help="report only, write nothing")
    ap.add_argument("--refresh", action="store_true", help="re-download the export (1 request)")
    ap.add_argument("--csv", type=pathlib.Path, help="use this CSV instead of the cache")
    ap.add_argument("--no-source-aliases", action="store_true",
                    help="match on the export's primary name only")
    args = ap.parse_args()

    print("Loading entities from CUE...", file=sys.stderr)
    entities = load_entities()
    persons, meta = load_persons(refresh=args.refresh, path=args.csv)
    print(f"  {len(entities)} entities; {len(persons)} export persons "
          f"(fetched {meta['fetched_at']})", file=sys.stderr)

    result = match(entities, persons, source_aliases=not args.no_source_aliases)
    existing = existing_ids()
    rows, report = reconcile(entities, result, persons, existing)
    by = summary(entities, result, persons, rows)
    print(f"\n--- Changes vs {OVERLAY.name} ({len(existing)} IDs) ---", file=sys.stderr)
    for line in report:
        print("  " + line, file=sys.stderr)
    if args.dry_run:
        return
    notes = [n for _, n in rows.values()]
    counts = (f"{sum(1 for n in notes if not n)} name = name, "
              f"{sum(1 for n in notes if 'export alias' in n)} via an export alias, "
              f"{sum(1 for n in notes if n.startswith('our alias') and 'export alias' not in n)} via our alias, "
              f"{by['fuzzy']} fuzzy, {kept_count(report)} kept")
    text = render(rows, meta, counts)
    if args.stdout:
        sys.stdout.write(text)
    else:
        OVERLAY.write_text(text)
        print(f"\nWrote {OVERLAY.name} ({len(rows)} IDs)", file=sys.stderr)


if __name__ == "__main__":
    main()
