#!/usr/bin/env python3
"""Write scripts/schemaorg_domains.json, the pinned Schema.org domain table (ticket 75).

Usage:
    python3 -I scripts/schemaorg_extract.py DUMP --release R --retrieved YYYY-MM-DD

DUMP is a local copy of https://schema.org/version/latest/schemaorg-current-https.jsonld
(download it to a scratch directory; it is about 1.5 MB and is not committed).
The output keeps only the terms in TERMS: for each property its
schema:domainIncludes, for each class itself plus every superclass. That is all
scripts/jsonld_check.py needs. Add a term here when the JSON-LD starts using it,
then re-run against a fresh dump.

Schema.org is licensed CC BY-SA 3.0 (https://schema.org/docs/terms.html); the
extract carries that licence and attribution in its "source" block.
Stdlib only.
"""

import argparse
import hashlib
import json
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent / "schemaorg_domains.json"
URL = "https://schema.org/version/latest/schemaorg-current-https.jsonld"

# Classes the JSON-LD emits or the context maps to.
CLASSES = [
    "Thing", "Action", "CreativeWork", "Dataset", "DataDownload", "DigitalDocument",
    "DonateAction", "FinancialService", "LegalService", "MediaObject", "MoneyTransfer",
    "NGO", "Organization", "PayAction", "Person", "Place", "PropertyValue", "Report", "Vehicle",
]
# Properties the JSON-LD emits or the context maps to.
PROPERTIES = [
    "abstract", "agent", "alternateName", "archivedAt", "birthDate", "contentUrl", "creator",
    "dateCreated", "dateModified", "deathDate", "description", "distribution", "encoding",
    "encodingFormat", "foundingDate", "identifier", "isAccessibleForFree", "keywords", "license",
    "mentions", "name", "participant", "propertyID", "recipient", "sameAs",
    "sha256", "spatialCoverage", "startTime", "subjectOf", "temporalCoverage", "url",
    "variableMeasured", "version",
]


def _ids(v):
    if v is None:
        return []
    return [x["@id"] for x in (v if isinstance(v, list) else [v])]


def _local(i):
    return i[len("schema:"):] if i.startswith("schema:") else None


def extract(dump):
    graph = {n["@id"]: n for n in dump["@graph"]}
    parents = {}
    for i, n in graph.items():
        name = _local(i)
        if name and "rdfs:Class" in (n["@type"] if isinstance(n["@type"], list) else [n["@type"]]):
            parents[name] = [p for p in map(_local, _ids(n.get("rdfs:subClassOf"))) if p]

    def ancestors(c):
        seen, todo = [], [c]
        while todo:
            x = todo.pop(0)
            if x not in seen:
                seen.append(x)
                todo += parents.get(x, [])
        return seen

    classes, properties = {}, {}
    for c in sorted(CLASSES):
        if c not in parents:
            raise KeyError(f"class {c} not in the dump")
        classes[c] = ancestors(c)
    for p in sorted(PROPERTIES):
        n = graph.get("schema:" + p)
        if n is None:
            raise KeyError(f"property {p} not in the dump")
        properties[p] = sorted(d for d in map(_local, _ids(n.get("schema:domainIncludes"))) if d)
    return classes, properties


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("dump", type=Path)
    ap.add_argument("--release", required=True, help="Schema.org release the dump is, e.g. 30.1")
    ap.add_argument("--retrieved", required=True, help="date the dump was downloaded, YYYY-MM-DD")
    ap.add_argument("--out", type=Path, default=OUT)
    args = ap.parse_args(argv)

    raw = args.dump.read_bytes()
    classes, properties = extract(json.loads(raw))
    out = {
        "source": {
            "url": URL,
            "release": args.release,
            "retrieved": args.retrieved,
            "sha256": hashlib.sha256(raw).hexdigest(),
            "licence": "CC BY-SA 3.0 (https://schema.org/docs/terms.html)",
            "attribution": "Extract of the Schema.org vocabulary (https://schema.org), CC BY-SA 3.0",
            "made_by": "scripts/schemaorg_extract.py",
            "note": "classes: each class with its superclasses; properties: schema:domainIncludes. Only the terms the repo's JSON-LD uses.",
        },
        "classes": classes,
        "properties": properties,
    }
    args.out.write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {args.out.name}: {len(classes)} classes, {len(properties)} properties")
    return 0


if __name__ == "__main__":
    sys.exit(main())
