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
  - Every key in site/data/wikidata_enriched.json is allowlisted (ticket 72):
    each record holds only qid/properties, and each property name is in
    scripts/enrichment_allowlist.py. Adding a property means editing that file.
  - site/data/irs990_summary.json (SRC-025, ticket 78) holds only the keys in
    IRS990_* of scripts/enrichment_allowlist.py; every foundation and grant
    recipient is an entity ID in entities.json and every document_id is in
    documents.json, so no name outside the graph (such as a hashed candidate
    from a 990) can be published through it. Amounts are integers or null.

  - FEC documents (doc IDs starting FEC-, SRC-026, ticket 77) in any JSON file
    hold only the fields in enrichment_allowlist.FEC_DOCUMENT, no key from
    FEC_NEVER at any depth, and no ZIP-shaped or street-address-shaped text
    (contributor addresses are never published).

  - Companies House documents (doc IDs starting UKCH-, SRC-028, ticket 89) in
    any JSON file hold only the fields in enrichment_allowlist.CH_DOCUMENT, no
    key from CH_NEVER at any depth (registered office addresses; officers'
    residential addresses, dates of birth, nationality and other personal
    details, for when officer appointments are added), and no UK-postcode-shaped
    text.
  - GLEIF documents (doc IDs starting GLEIF-, SRC-027, ticket 88) hold only the
    fields in enrichment_allowlist.GLEIF_DOCUMENT and no street-address-shaped
    text (identifiers and relationship facts only).
Exit 1 with one line per problem; exit 0 when clean.
"""
import json
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import enrichment_allowlist as allowlist  # noqa: E402

NEVER_PUBLISHED = pathlib.Path(__file__).resolve().parent / "never_published.txt"


def _forbidden_files():
    """Basenames of the never-published paths under site/data (ticket 83)."""
    lines = NEVER_PUBLISHED.read_text().splitlines() if NEVER_PUBLISHED.exists() else []
    return tuple(sorted(p.rsplit("/", 1)[-1] for p in lines
                        if p.startswith("site/data/") and not p.startswith("#")))


FORBIDDEN_FILES = _forbidden_files() or ("propublica_enriched.json",)
FORBIDDEN_KEYS = frozenset({"email", "father", "mother", "spouse", "child", "sibling", "partner",
                            "residence", "date_of_birth", "cause_of_death", "place_of_burial", "find_a_grave"})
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


def _unlisted_keys(wd, data):
    """Yield a problem for each key outside the Wikidata allowlist."""
    if not isinstance(data, dict):
        yield f"{wd}: $: expected an object of entity records"
        return
    props = allowlist.wikidata_keys()
    for ent, rec in data.items():
        if not isinstance(rec, dict):
            yield f"{wd}: $.{ent}: expected an object"
            continue
        for k in rec:
            if k not in allowlist.WIKIDATA_RECORD_KEYS:
                yield f"{wd}: $.{ent}.{k}: key {k!r} not allowlisted (scripts/enrichment_allowlist.py)"
        p = rec.get("properties", {})
        if not isinstance(p, dict):
            yield f"{wd}: $.{ent}.properties: expected an object"
            continue
        for k in p:
            if k not in props and k not in FORBIDDEN_KEYS:
                yield f"{wd}: $.{ent}.properties.{k}: property {k!r} not allowlisted (scripts/enrichment_allowlist.py)"


def _irs990_problems(data_dir):
    """Yield a problem for each key, ID or value outside the 990 summary rules."""
    f = data_dir / "irs990_summary.json"
    if not f.exists():
        return
    try:
        data = json.loads(f.read_text(encoding="utf-8"))
        ents = json.loads((data_dir / "entities.json").read_text(encoding="utf-8"))
        docs = json.loads((data_dir / "documents.json").read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        yield f"{f}: cannot read it, entities.json or documents.json: {e}"
        return

    def keys(path, rec, allowed):
        if not isinstance(rec, dict):
            yield f"{f}: {path}: expected an object"
            return
        for k in rec:
            if k not in allowed:
                yield f"{f}: {path}.{k}: key {k!r} not allowlisted (scripts/enrichment_allowlist.py)"

    def entity(path, eid):
        if not isinstance(eid, str) or eid not in ents:
            yield f"{f}: {path}: {eid!r} is not an entity ID in entities.json"

    def amount(path, v):
        if v is not None and (not isinstance(v, int) or isinstance(v, bool)):
            yield f"{f}: {path}: expected an integer amount or null"

    yield from keys("$", data, allowlist.IRS990_SUMMARY)
    if not isinstance(data, dict):
        return
    founds = data.get("foundations", {})
    if not isinstance(founds, dict):
        yield f"{f}: $.foundations: expected an object"
        return
    for eid, rec in founds.items():
        base = f"$.foundations.{eid}"
        yield from entity(base, eid)
        yield from keys(base, rec, allowlist.IRS990_FOUNDATION)
        if not isinstance(rec, dict):
            continue
        filings = rec.get("filings", [])
        if not isinstance(filings, list):
            yield f"{f}: {base}.filings: expected a list"
            continue
        for i, fl in enumerate(filings):
            fp = f"{base}.filings[{i}]"
            yield from keys(fp, fl, allowlist.IRS990_FILING)
            if not isinstance(fl, dict):
                continue
            if fl.get("document_id") not in docs:
                yield f"{f}: {fp}.document_id: {fl.get('document_id')!r} is not in documents.json"
            for k in ("revenue", "expenses", "assets_eoy", "grants_paid"):
                yield from amount(f"{fp}.{k}", fl.get(k))
            grants = fl.get("grants", [])
            if not isinstance(grants, list):
                yield f"{f}: {fp}.grants: expected a list"
                continue
            for j, g in enumerate(grants):
                gp = f"{fp}.grants[{j}]"
                yield from keys(gp, g, allowlist.IRS990_GRANT)
                if isinstance(g, dict):
                    yield from entity(f"{gp}.recipient", g.get("recipient"))
                    yield from amount(f"{gp}.amount", g.get("amount"))


FEC_ZIP_RE = re.compile(r"\b\d{5}(?:-\d{4})?\b")
FEC_STREET_RE = re.compile(r"(?<![$,.\d])\b\d+[A-Z]?\s+(?:[A-Za-z0-9.]+\s+){0,4}(?:st|street|ave|avenue|rd|road|blvd|"
                           r"boulevard|dr|drive|ln|lane|pl|place|way|ct|court|ter|terrace|pkwy|"
                           r"parkway|hwy|highway|suite|ste|apt|po box)\b", re.I)
FEC_FILINGS = re.compile(r"FEC filing IDs:.*$", re.S)


def _fec_docs(node, prefix="FEC-"):
    """Yield (doc_id, body) for every document whose ID starts with prefix anywhere in node."""
    if isinstance(node, dict):
        for k, v in node.items():
            if isinstance(k, str) and k.startswith(prefix) and isinstance(v, dict):
                yield k, v
            elif isinstance(v, (dict, list)):
                yield from _fec_docs(v, prefix)
    elif isinstance(node, list):
        for v in node:
            yield from _fec_docs(v, prefix)


def gleif_problems(path, data):
    """Problems with the GLEIF documents in one parsed JSON file (SRC-027)."""
    for doc_id, body in _fec_docs(data, "GLEIF-"):
        for k in (body if "doc_type" in body else ()):
            if k not in allowlist.GLEIF_DOCUMENT:
                yield f"{path}: {doc_id}.{k}: key {k!r} not allowlisted for GLEIF documents"
        for p, key, text in _walk(body, f"$.{doc_id}"):
            if key is None and not p.endswith((".mentions", ".doc_id", ".url")) \
                    and FEC_STREET_RE.search(text):
                yield f"{path}: {p}: street-address-shaped text in a GLEIF document (privacy)"


def fec_problems(path, data):
    """Problems with the FEC documents in one parsed JSON file."""
    for doc_id, body in _fec_docs(data):
        # Field allowlist for document records only; derived views keyed by doc ID
        # (analysis.json counts) still get the key and text checks below.
        for k in (body if "doc_type" in body else ()):
            if k not in allowlist.FEC_DOCUMENT:
                yield f"{path}: {doc_id}.{k}: key {k!r} not allowlisted for FEC documents"
        for p, key, text in _walk(body, f"$.{doc_id}"):
            if key is not None:
                if key.lower() in allowlist.FEC_NEVER:
                    yield f"{path}: {p}.{key}: forbidden key {key!r} (contributor address or personal data)"
                continue
            if p.endswith((".mentions", ".doc_id")):
                continue
            # Filing IDs are digit runs too; only the text before them is checked for ZIPs.
            if FEC_ZIP_RE.search(FEC_FILINGS.sub("", text)):
                yield f"{path}: {p}: ZIP-shaped number in an FEC document (privacy)"
            if FEC_STREET_RE.search(text):
                yield f"{path}: {p}: street-address-shaped text in an FEC document (privacy)"


UK_POSTCODE_RE = re.compile(r"\b(?:GIR ?0AA|[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2})\b")


def _prefixed_docs(node, prefix):
    """Yield (doc_id, body) for every document keyed `prefix...` anywhere in node."""
    if isinstance(node, dict):
        for k, v in node.items():
            if isinstance(k, str) and k.startswith(prefix) and isinstance(v, dict):
                yield k, v
            elif isinstance(v, (dict, list)):
                yield from _prefixed_docs(v, prefix)
    elif isinstance(node, list):
        for v in node:
            yield from _prefixed_docs(v, prefix)


def ch_problems(path, data):
    """Problems with the Companies House documents in one parsed JSON file."""
    for doc_id, body in _prefixed_docs(data, "UKCH-"):
        for k in (body if "doc_type" in body else ()):
            if k not in allowlist.CH_DOCUMENT:
                yield f"{path}: {doc_id}.{k}: key {k!r} not allowlisted for Companies House documents"
        for p, key, text in _walk(body, f"$.{doc_id}"):
            if key is not None:
                if key.lower() in allowlist.CH_NEVER:
                    yield f"{path}: {p}.{key}: forbidden key {key!r} (address or officer personal data)"
                continue
            if p.endswith((".mentions", ".doc_id", ".url")):
                continue
            if UK_POSTCODE_RE.search(text):
                yield f"{path}: {p}: UK-postcode-shaped text in a Companies House document (privacy)"


def problems(data_dir):
    data_dir = pathlib.Path(data_dir)
    for name in FORBIDDEN_FILES:
        if (data_dir / name).exists():
            yield f"{data_dir / name}: must not be published (internal only, SRC-024)"
    for f in sorted(data_dir.glob("*")):
        if f.is_file() and f.stat().st_size == 0:
            yield f"{f}: empty export (0 bytes)"
    yield from _irs990_problems(data_dir)

    for f in sorted(data_dir.glob("*.json")):
        if f.stat().st_size == 0:
            continue  # reported above
        try:
            fdata = json.loads(f.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue  # unreadable JSON is reported by the checks that own the file
        yield from fec_problems(f, fdata)
        yield from ch_problems(f, fdata)
        yield from gleif_problems(f, fdata)
    wd = data_dir / "wikidata_enriched.json"
    if not wd.exists():
        return
    try:
        data = json.loads(wd.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        yield f"{wd}: cannot read: {e}"
        return
    yield from _unlisted_keys(wd, data)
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
