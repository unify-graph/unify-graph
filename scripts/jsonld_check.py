#!/usr/bin/env python3
"""Check that the published JSON-LD uses Schema.org properties only on types in their domain (ticket 75).

Usage:
    python3 -I scripts/jsonld_check.py     # check; exit 1 on any problem

Checks, against the pinned extract scripts/schemaorg_domains.json:

  site/index.html               the Dataset block (context https://schema.org)
  site/data/linked_data.jsonld  documents and flows as Schema.org nodes (exports.cue)
  site/data/graph.json          nodes and links, read through site/data/context.jsonld
  site/data/context.jsonld      every Schema.org term it maps is in the extract

A property expanding to https://schema.org/<p> must have, among the node's
types or their superclasses, one of <p>'s domainIncludes. A node with no
Schema.org type counts as Thing. Local terms (the @vocab namespace) and other
vocabularies (dcterms, foaf) are skipped. A Schema.org property or class
missing from the extract is a problem: add it to TERMS in
scripts/schemaorg_extract.py and regenerate the extract.

Range is not checked (the amount blocker in docs/SCHEMA-ORG.md is about range).
The context handling is the small subset this repo uses: term and prefix
definitions, @vocab, @id/@type aliases and property-scoped contexts. It is not
a JSON-LD processor. Needs a build first (`just build`). Stdlib only.
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TABLE = Path(__file__).resolve().parent / "schemaorg_domains.json"
INDEX = ROOT / "site" / "index.html"
DATA_DIR = ROOT / "site" / "data"
CONTEXT = DATA_DIR / "context.jsonld"

SDO = "https://schema.org/"
SCHEMA_CONTEXTS = ("https://schema.org", "https://schema.org/", "http://schema.org", "http://schema.org/")
BLOCK_RE = re.compile(r'<script type="application/ld\+json">\n(.*?)\n</script>', re.S)


def load_table(path=TABLE):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def in_domain(table, types, prop):
    domains = set(table["properties"].get(prop, ()))
    for t in types or ["Thing"]:
        if domains & set(table["classes"].get(t, ())):
            return True
    return False


class Context:
    """Active context: term definitions merged from outer to inner."""

    def __init__(self, raw=None, parent=None):
        self.terms = dict(parent.terms) if parent else {}
        if raw is None:
            return
        for r in raw if isinstance(raw, list) else [raw]:
            if isinstance(r, str):
                if r.rstrip("/") in [c.rstrip("/") for c in SCHEMA_CONTEXTS]:
                    self.terms["@vocab"] = SDO
                elif r == "data/context.jsonld" or r.endswith("context.jsonld"):
                    self.terms.update(json.loads(CONTEXT.read_text(encoding="utf-8"))["@context"])
                else:
                    raise ValueError(f"unknown remote context {r!r}")
            elif isinstance(r, dict):
                self.terms.update(r)

    def _iri(self, value):
        if value.startswith("@") or "://" in value:
            return value
        if ":" in value:
            prefix, rest = value.split(":", 1)
            base = self.terms.get(prefix)
            if isinstance(base, str):
                return base + rest
        return value

    def expand(self, term, vocab=True):
        d = self.terms.get(term)
        if isinstance(d, str):
            return self._iri(d)
        if isinstance(d, dict) and "@id" in d:
            return self._iri(d["@id"])
        if term.startswith("@") or "://" in term:
            return term
        if ":" in term:
            return self._iri(term)
        return (self.terms.get("@vocab") or "") + term if vocab else term

    def child(self, term):
        d = self.terms.get(term)
        if isinstance(d, dict) and "@context" in d:
            return Context(d["@context"], parent=self)
        return self


def _sdo_name(iri):
    return iri[len(SDO):] if iri.startswith(SDO) else None


def check_document(doc, table, context=None, label="$"):
    """Problems (strings) for one JSON-LD document or node tree."""
    out = []
    ctx = Context(context) if context is not None else Context()

    def node(n, ctx, path):
        if "@context" in n:
            ctx = Context(n["@context"], parent=ctx)
        aliases = {k for k in n if ctx.expand(k) in ("@type", "@id", "@context")}
        type_keys = [k for k in n if ctx.expand(k) == "@type"]
        types = []
        for k in type_keys:
            vals = n[k] if isinstance(n[k], list) else [n[k]]
            for v in vals:
                name = _sdo_name(ctx.expand(v, vocab=True))
                if name is None:
                    continue
                if name not in table["classes"]:
                    out.append(f"{path}: class {name} is not in the pinned extract")
                    continue
                types.append(name)
        for k, v in n.items():
            if k in ("@graph", "@included"):
                value(v, ctx, f"{path}.{k}")
                continue
            if k in aliases or k.startswith("@"):
                continue
            prop = _sdo_name(ctx.expand(k))
            if prop is not None:
                if prop not in table["properties"]:
                    out.append(f"{path}.{k}: property {prop} is not in the pinned extract")
                elif not in_domain(table, types, prop):
                    have = "/".join(types) or "untyped (Thing)"
                    out.append(f"{path}.{k}: {prop} is not a property of {have} "
                               f"(domain: {', '.join(table['properties'][prop])})")
            value(v, ctx.child(k), f"{path}.{k}")

    def value(v, ctx, path):
        if isinstance(v, list):
            for i, x in enumerate(v):
                value(x, ctx, f"{path}[{i}]")
        elif isinstance(v, dict) and "@value" not in v:
            node(v, ctx, path)

    if isinstance(doc, dict):
        node(doc, ctx, label)
    else:
        value(doc, ctx, label)
    return out


def check_context_terms(raw, table, parent=None, where="context.jsonld"):
    """Every Schema.org IRI the context maps must be a property or class in the extract."""
    ctx = Context(raw, parent=parent)
    out = []
    for term, d in raw.items():
        if term.startswith("@"):
            continue
        name = _sdo_name(ctx.expand(term))
        if name and name not in table["properties"] and name not in table["classes"]:
            out.append(f"{where}: {term} maps to schema:{name}, not in the pinned extract")
        if isinstance(d, dict) and isinstance(d.get("@context"), dict):
            out += check_context_terms(d["@context"], table, parent=ctx, where=f"{where}/{term}")
    return out


def main(argv=None):
    table = load_table()
    problems = []
    try:
        raw = json.loads(CONTEXT.read_text(encoding="utf-8"))["@context"]
    except (OSError, ValueError, KeyError) as e:
        print(f"jsonld-check: cannot read {CONTEXT.relative_to(ROOT)}: {e}", file=sys.stderr)
        return 1
    problems += check_context_terms(raw, table)

    blocks = BLOCK_RE.findall(INDEX.read_text(encoding="utf-8"))
    for i, b in enumerate(blocks):
        problems += check_document(json.loads(b), table, label=f"site/index.html#ld{i}")

    for name in ("linked_data.jsonld", "graph.json"):
        f = DATA_DIR / name
        if not f.is_file():
            problems.append(f"site/data/{name} is missing; run `just build` first")
            continue
        problems += check_document(json.loads(f.read_text(encoding="utf-8")), table, label=f"site/data/{name}")

    for p in problems:
        print(p, file=sys.stderr)
    if problems:
        print(f"jsonld-check: {len(problems)} problem(s)", file=sys.stderr)
        return 1
    print("jsonld-check: ok (Dataset markup, linked_data.jsonld, graph.json, context.jsonld)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
