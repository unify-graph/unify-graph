#!/usr/bin/env python3
"""Fail if the published site data carries data we decided not to publish.

Usage: python3 -I scripts/check_site_data.py [SITE_DATA_DIR]   (default site/data)

Checks (maintainer decisions 2026-12-10):
  - site/data/propublica_enriched.json must not exist: ProPublica's Data Terms
    forbid stand-alone redistribution, so that file is internal only (SRC-024).
  - no file in site/data may be empty: an export that wrote 0 bytes (as
    graph.gexf once did) is a failed export (ticket 65).
  - site/data/wikidata_enriched.json must hold no family-member or email keys
    (email, father, mother, spouse, child, sibling, partner) at any depth, and
    no email-shaped string anywhere (keys or values).
Exit 1 with one line per problem; exit 0 when clean.
"""
import json
import pathlib
import re
import sys

FORBIDDEN_FILES = ("propublica_enriched.json",)
FORBIDDEN_KEYS = frozenset({"email", "father", "mother", "spouse", "child", "sibling", "partner"})
EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}")


def _walk(node, path):
    """Yield (path, key_or_None, string) for every key and string value."""
    if isinstance(node, dict):
        for k, v in node.items():
            yield path, k, k
            yield from _walk(v, f"{path}.{k}")
    elif isinstance(node, list):
        for i, v in enumerate(node):
            yield from _walk(v, f"{path}[{i}]")
    elif isinstance(node, str):
        yield path, None, node


def problems(data_dir):
    data_dir = pathlib.Path(data_dir)
    for name in FORBIDDEN_FILES:
        if (data_dir / name).exists():
            yield f"{data_dir / name}: must not be published (internal only, SRC-024)"
    for f in sorted(data_dir.glob("*")):
        if f.is_file() and f.stat().st_size == 0:
            yield f"{f}: empty export (0 bytes)"
    wd = data_dir / "wikidata_enriched.json"
    if not wd.exists():
        return
    try:
        data = json.loads(wd.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        yield f"{wd}: cannot read: {e}"
        return
    for path, key, text in _walk(data, "$"):
        if key is not None and key in FORBIDDEN_KEYS:
            yield f"{wd}: {path}.{key}: forbidden key {key!r} (privacy)"
        elif EMAIL_RE.search(text):
            yield f"{wd}: {path}: email-shaped string (privacy)"


def main(argv):
    data_dir = argv[1] if len(argv) > 1 else "site/data"
    found = list(problems(data_dir))
    for p in found:
        print(f"check-site-data: {p}", file=sys.stderr)
    if found:
        return 1
    print(f"check-site-data: {data_dir} OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
