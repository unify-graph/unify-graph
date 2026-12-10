#!/usr/bin/env python3
"""Inspect one candidate record without printing a withheld name (ticket 62).

  python3 -I scripts/candidate_inspect.py KEY_OR_HASH_PREFIX [--history]
  just candidate 6694dc39 [--history]

For a hashed record it prints what is safe to show: the committed record (all
hashes), the local entry's field names, each source with its document ID or,
for a slug or lead, only whether the slug is the record's own (slugified name
== slug), and how the name relates to the graph's entities (exact / near /
none, with entity IDs and score). It never prints a name, alias or slug of a
hashed record. A plain record's name is public and is shown.

--history repeats the source view for every copy of the local names file in
$UNIFY_STATE_DIR/names-backups/ and for every commit of .kb/candidates.cue that adds
or removes the key (git log -S), so "when did this record gain or lose a source" is one call.

Records are found by parsing, never by reading a fixed window of text: a
neighbouring record's fields are never attributed to this one.
"""
from __future__ import annotations

import argparse
import difflib
import json
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _match  # noqa: E402
import candidate_sweep as cs  # noqa: E402

SLUG_SOURCES = {"epstein_exposed", "rhowardstone_v6"}


def slugify(s: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", unicodedata.normalize("NFKD", s)
                  .encode("ascii", "ignore").decode().lower()).strip("-")


def find(keys, ref):
    refs = {ref} if ref.startswith("sha256:") else {ref, "sha256:" + ref}
    exact = [k for k in keys if k in refs]
    hits = exact or sorted(k for k in keys if any(k.startswith(r) for r in refs))
    if not hits:
        sys.exit(f"candidate_inspect: no record matches {ref!r}")
    if len(hits) > 1:
        sys.exit(f"candidate_inspect: {len(hits)} records match {ref!r}; give more of the key")
    return hits[0]


def source_view(entry, plain=False):
    """{source: shown value} for a local entry or plain record."""
    name = entry.get("name") or ""
    out = {}
    for kind in ("extractions", "leads"):
        for src, v in sorted((entry.get(kind) or {}).items()):
            label = src if kind == "extractions" else f"{src} (lead)"
            if src in SLUG_SOURCES and not plain:
                out[label] = "own slug" if v == slugify(name) else "SLUG OF ANOTHER NAME"
            else:
                out[label] = v
    return out


def entity_relation(name):
    if not name:
        return "unknown (no local entry)"
    ents = [{"id": k, **v} for k, v in _match.load_entities().items()]
    m = _match.Matcher(ents, _match.entity_names, ident=lambda e: e["id"])
    exact = sorted({rid for n in cs.variants([name]) for rid in m.index.get(_match.normalize(n), {})})
    if exact:
        return f"exact: {', '.join(exact)} (the sweep drops it)"
    near = {}
    for n in cs.variants([name]):
        k = _match.normalize(n)
        if not _match.fuzzable(k):
            continue
        for sk in difflib.get_close_matches(k, m.fuzzy_keys, n=5, cutoff=_match.FUZZY_THRESHOLD):
            score = difflib.SequenceMatcher(None, k, sk).ratio()
            for rid in m.index[sk]:
                near[rid] = max(near.get(rid, 0), score)
    if near:
        return "near: " + ", ".join(f"{r} ({s:.3f})" for r, s in sorted(near.items(), key=lambda x: -x[1]))
    return "none"


def local_of(path: Path):
    mt = cs.LOCAL_RE.search(path.read_text())
    return json.loads(mt.group(1)) if mt else None


def history(key):
    print("history: local names-file copies")
    backups = sorted((cs.STATE / "names-backups").glob("*.cue")) + [cs.LOCAL]
    for b in backups:
        try:
            loc = local_of(b)
        except (OSError, ValueError):
            loc = None
        if loc is None:
            print(f"  {b.name}: unreadable")
            continue
        e = (loc.get("hashed") or {}).get(key) or (loc.get("protected") or {}).get(key)
        print(f"  {b.name}: " + ("absent" if e is None else json.dumps(source_view(e))))
    print("history: commits of .kb/candidates.cue that add or remove the key")
    log = subprocess.run(["git", "log", "--format=%h %cs", "-S", key, "--", ".kb/candidates.cue"],
                         cwd=cs.REPO, capture_output=True, text=True).stdout.split("\n")
    rec_re = re.compile(r"^\t" + re.escape(json.dumps(key) if ":" in key else key) + r": (\{.*\})$", re.M)
    status_re = re.compile(r'status: "(\w+)"')
    ext_re = re.compile(r"extractions: \{([^}]*)\}")
    src_re = re.compile(r'"?([\w:]+)"?: "')
    for line in filter(None, log):
        sha = line.split()[0]
        text = subprocess.run(["git", "show", f"{sha}:.kb/candidates.cue"], cwd=cs.REPO,
                              capture_output=True, text=True).stdout
        m = rec_re.search(text)
        if not m:
            print(f"  {line}: record absent")
            continue
        st, ex = status_re.search(m.group(1)), ext_re.search(m.group(1))
        srcs = src_re.findall(ex.group(1)) if ex else []
        print(f"  {line}: status {st.group(1) if st else '?'}, extractions {srcs}")

def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ref", help="plain key, sha256:… key or a hash prefix")
    ap.add_argument("--history", action="store_true")
    args = ap.parse_args(argv)
    existing = cs.load_existing()
    local = cs.load_local()
    key = find(set(existing) | set(local["hashed"]) | set(local["protected"]), args.ref)
    rec = existing.get(key)
    plain = rec is not None and "key_hash" not in rec
    print(f"key: {key} ({'plain' if plain else 'hashed'})")
    print("committed: " + (json.dumps(rec, sort_keys=True) if rec else "absent from candidates.cue"))
    entry = local["hashed"].get(key) or local["protected"].get(key)
    if plain:
        print("sources: " + json.dumps(source_view(rec, plain=True)))
        name = rec["name"]
    elif entry:
        print(f"local fields: {sorted(entry)}")
        print("sources: " + json.dumps(source_view(entry)))
        name = entry.get("name")
    else:
        print("local entry: absent (no local names file, or not in it)")
        name = None
    print("entities: " + entity_relation(name))
    if args.history:
        history(key)
    return 0


if __name__ == "__main__":
    sys.exit(main())
