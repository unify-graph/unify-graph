#!/usr/bin/env python3
"""Fetch the kabasshouse DOJ OCR documents layer (SRC-023, ADR-013).

Downloads, at the pinned dataset commit, only the 15 data/documents parquet
files plus LICENSE and PROVENANCE.md into the gitignored .cache/doj-ocr/
(about 0.63 GB). Each file is checked against its pinned sha256; the
manifest (.cache/doj-ocr/manifest.json) records URL, sha256, size and
retrieval time. Resumable: a partial download continues with an HTTP Range
request. On rerun every file is re-hashed; a mismatching file is fetched
again. The recovered_redactions layer is refused by path.

The files are untrusted data: never executed, only parsed with python3 -I.

Usage:
  python3 -I scripts/doj_ocr_fetch.py           # fetch / verify
  python3 -I scripts/doj_ocr_fetch.py --check   # verify only, no network
"""
from __future__ import annotations

import argparse
import json
import pathlib
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _doj_ocr  # noqa: E402

UA = "unify-graph-doj-ocr-fetch/1 (research)"


def download(url: str, dest: pathlib.Path) -> None:
    part = dest.with_name(dest.name + ".part")
    have = part.stat().st_size if part.exists() else 0
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    if have:
        req.add_header("Range", f"bytes={have}-")
    try:
        resp = urllib.request.urlopen(req, timeout=120)
    except urllib.error.HTTPError as e:
        if e.code == 416:       # already complete
            part.replace(dest)
            return
        raise
    with resp:
        mode = "ab" if have and resp.status == 206 else "wb"
        with open(part, mode) as f:
            while True:
                block = resp.read(1 << 20)
                if not block:
                    break
                f.write(block)
    part.replace(dest)


def _utc(ts: float) -> str:
    return datetime.fromtimestamp(ts, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def fetch(cache: pathlib.Path, check_only=False) -> int:
    mpath = cache / _doj_ocr.MANIFEST
    try:
        manifest = json.loads(mpath.read_text())
    except (FileNotFoundError, ValueError):
        manifest = {}
    if manifest.get("revision") != _doj_ocr.REVISION:
        manifest = {"dataset": _doj_ocr.DATASET, "revision": _doj_ocr.REVISION, "files": {}}
    files = manifest["files"]
    bad = 0
    for rel, want in sorted(_doj_ocr.PINS.items()):
        url = _doj_ocr.url_for(rel)     # refuses recovered_redactions
        dest = cache / rel
        got = _doj_ocr.sha256_file(dest) if dest.is_file() else None
        if got != want and not check_only:
            dest.parent.mkdir(parents=True, exist_ok=True)
            for _ in (1, 2):            # a corrupt resume starts the file over once
                dest.unlink(missing_ok=True)
                print(f"fetch {rel}", file=sys.stderr)
                download(url, dest)
                got = _doj_ocr.sha256_file(dest)
                if got == want:
                    break
            if got != want:
                dest.unlink(missing_ok=True)
        ok = got == want
        if ok and not check_only and (files.get(rel) or {}).get("sha256") != got:
            # sha256 as computed here; retrieval time is the file's mtime.
            files[rel] = {"url": url, "sha256": got, "size": dest.stat().st_size,
                          "retrieved_at": _utc(dest.stat().st_mtime)}
            mpath.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
        print(f"{'ok ' if ok else 'BAD'} {rel}", file=sys.stderr)
        bad += not ok
    total = sum((cache / r).stat().st_size for r in _doj_ocr.PINS if (cache / r).is_file())
    print(f"{len(_doj_ocr.PINS) - bad}/{len(_doj_ocr.PINS)} files verified, {total / 1e9:.2f} GB "
          f"in {cache}", file=sys.stderr)
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="verify only, no network")
    ap.add_argument("--cache", type=pathlib.Path, default=_doj_ocr.CACHE)
    args = ap.parse_args()
    sys.exit(fetch(args.cache, args.check))


if __name__ == "__main__":
    main()
