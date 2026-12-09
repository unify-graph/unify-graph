#!/usr/bin/env python3
"""doj-rescan SHA-256 mirror overlay (SRC-022, ADR-006 mirror role, ticket 21).

Reads the rhowardstone/doj-rescan manifest (release hashes-2026-09-14, one row
per EFTA file on justice.gov) and writes documents_mirror.cue (package creeps):

  documents: "<EFTA ID>": mirror: {sha256, snapshot, removed_from_origin?}

only for EFTA IDs already registered in the graph's document files. A mirror
adds no documents, citations or IDs (ADR-006). The registered set is read with
documents_mirror.cue left out, so a stale mirror entry can never keep an ID
alive.

Fields:
  sha256               the manifest's SHA-256, only for HTTP 200 rows
  snapshot             the release tag (constant SNAPSHOT)
  removed_from_origin  true only where the manifest recorded HTTP 404
                       (justice.gov did not serve the file at scan time);
                       left unset otherwise

The manifest is untrusted data: it lives in a gitignored cache
(.cache/doj-rescan/), must match the pinned release digest, is parsed only as
CSV, and every value written to CUE is checked against a strict pattern.
Run with `python3 -I`.

Usage:
  python3 -I scripts/doj_rescan_mirror.py [--csv PATH] [--dry-run]
"""
import argparse
import csv
import gzip
import hashlib
import json
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

SNAPSHOT = "hashes-2026-09-14"
ASSET = f"doj-rescan-{SNAPSHOT}.csv.gz"
URL = f"https://github.com/rhowardstone/doj-rescan/releases/download/{SNAPSHOT}/{ASSET}"
DIGEST = "16807fed1aca55885486138d4f780d73cbd76f72572e12a3ee922e352b8115b7"
UA = "unify-graph-doj-rescan-mirror/1.0"
REPO = Path(__file__).resolve().parent.parent
CACHE = REPO / ".cache" / "doj-rescan"
OUT = REPO / "documents_mirror.cue"

EFTA_RE = re.compile(r"^EFTA\d{8}$")
SHA_RE = re.compile(r"^[0-9a-f]{64}$")


def registered_efta():
    """EFTA document IDs registered in the graph, without documents_mirror.cue."""
    files = sorted(p.name for p in REPO.glob("*.cue") if p != OUT)
    cmd = ["mise", "exec", "--", "cue"] if shutil.which("mise") else ["cue"]
    out = subprocess.run(cmd + ["export", "-e", "documents"] + files, cwd=REPO,
                         check=True, capture_output=True, text=True)
    return {k for k in json.loads(out.stdout) if k.startswith("EFTA")}


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def fetch(dest):
    CACHE.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(".part")
    req = urllib.request.Request(URL, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=120) as r, open(tmp, "wb") as f:
        shutil.copyfileobj(r, f, 1 << 20)
    tmp.replace(dest)


def read_manifest(path, wanted):
    csv.field_size_limit(1 << 16)
    rows, total = {}, 0
    with gzip.open(path, "rt", newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            total += 1
            efta = r.get("efta", "")
            if efta in wanted:
                if efta in rows:
                    sys.exit(f"duplicate manifest row for {efta}")
                rows[efta] = (r.get("status", ""), r.get("sha256", ""))
    return rows, total


def mirror_for(status, sha):
    m = {"snapshot": SNAPSHOT}
    if status == "200":
        if not SHA_RE.match(sha):
            return None
        m["sha256"] = sha
    elif status == "404":
        m["removed_from_origin"] = True
    else:
        return None  # 502 / too_large: no fact to record
    return m


def render(mirrors, counts):
    lines = [
        "// doj-rescan mirror overlay (SRC-022, ADR-006). GENERATED; do not edit.",
        "// Regenerate: mise exec -- python3 -I scripts/doj_rescan_mirror.py",
        f"// Source: {URL}",
        f"// Asset sha256 {DIGEST}; snapshot = release tag {SNAPSHOT}",
        "// Only EFTA IDs already registered in the graph; adds no documents,",
        "// citations or IDs. removed_from_origin is set only where the manifest",
        "// recorded HTTP 404 at scan time.",
        f"// Registered EFTA: {counts['registered']}; mirrored: {counts['mirrored']};"
        f" removed: {counts['removed']}; not in manifest: {counts['missing']}",
        "package creeps",
        "",
        "documents: {",
    ]
    for efta in sorted(mirrors):
        assert EFTA_RE.match(efta)
        m = mirrors[efta]
        parts = []
        if "removed_from_origin" in m:
            parts.append("removed_from_origin: true")
        if "sha256" in m:
            parts.append(f'sha256: "{m["sha256"]}"')
        parts.append(f'snapshot: "{m["snapshot"]}"')
        lines.append(f'\t"{efta}": mirror: {{{", ".join(parts)}}}')
    lines.append("}")
    return "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--csv", type=Path, default=CACHE / ASSET,
                    help="manifest .csv.gz (default: cached release asset)")
    ap.add_argument("--dry-run", action="store_true", help="print counts only")
    args = ap.parse_args()

    if not args.csv.exists():
        if args.csv != CACHE / ASSET:
            sys.exit(f"{args.csv}: not found")
        print(f"fetching {URL}", file=sys.stderr)
        fetch(args.csv)
    got = sha256_file(args.csv)
    if got != DIGEST:
        sys.exit(f"{args.csv}: sha256 {got} != pinned {DIGEST}")

    wanted = registered_efta()
    bad = sorted(k for k in wanted if not EFTA_RE.match(k))
    if bad:
        sys.exit(f"malformed EFTA document keys: {bad}")
    rows, total = read_manifest(args.csv, wanted)

    mirrors, skipped = {}, []
    for efta, (status, sha) in rows.items():
        m = mirror_for(status, sha)
        if m is None:
            skipped.append((efta, status))
        else:
            mirrors[efta] = m
    missing = sorted(wanted - rows.keys())
    counts = {
        "registered": len(wanted),
        "mirrored": len(mirrors),
        "removed": sum(1 for m in mirrors.values() if m.get("removed_from_origin")),
        "missing": len(missing),
    }
    print(f"manifest rows: {total}", file=sys.stderr)
    print(json.dumps(counts), file=sys.stderr)
    for efta in missing:
        print(f"not in manifest: {efta}", file=sys.stderr)
    for efta, status in sorted(skipped):
        print(f"skipped (status {status!r}): {efta}", file=sys.stderr)
    if args.dry_run:
        return
    OUT.write_text(render(mirrors, counts), encoding="utf-8")
    print(f"wrote {OUT.relative_to(REPO)}", file=sys.stderr)


if __name__ == "__main__":
    main()
