#!/usr/bin/env python3
"""Check (or regenerate) the Schema.org Dataset JSON-LD in site/index.html (ticket 71).

Usage:
    python3 -I scripts/dataset_markup.py          # check; exit 1 on any problem
    python3 -I scripts/dataset_markup.py --fix    # rewrite the owned fields in place

Google Dataset Search indexes the `<script type="application/ld+json">` block in
site/index.html. This script owns these fields of that block and leaves every
other field (name, description, keywords, coverage...) as written:

  distribution          one DataDownload per file in site/data (contentUrl under
                        BASE_URL, encodingFormat from the file extension, name),
                        plus the release zip on GitHub Releases
  version               CITATION.cff `version` (release label, YYYY.MM.DD)
  dateModified          CITATION.cff `date-released` (YYYY-MM-DD)
  license               CC BY 4.0
  creator               the project identity only, never a personal name
  isAccessibleForFree   true
  variableMeasured      the per-entity measures in graph.json (MEASURES), as PropertyValue

The file list comes from the built site/data directory, so run `just build`
first. Version and date come from CITATION.cff, never from the build clock, so
a rebuild does not change the tracked site/index.html. At a release: set
`version` and `date-released` in CITATION.cff, `just build`, then `--fix`.

The check fails when a site/data file is missing from the markup, when the
markup lists a file site/data lacks, when an owned field differs from what
`--fix` would write, or when a file has an extension with no known media type.
It assumes a full build (with .venv, `just setup`), which is what `just check`
and CI run: a build without .venv lacks networkx.json, graph.toon, graph.gexf,
graph.graphml and entities.ftm.jsonl, and the check then reports them as
listed but not built.

Stdlib only; runs under `python3 -I`.
"""

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INDEX = ROOT / "site" / "index.html"
DATA_DIR = ROOT / "site" / "data"
CITATION = ROOT / "CITATION.cff"

BASE_URL = "https://unify-graph.github.io/unify-graph/data/"
REPO_URL = "https://github.com/unify-graph/unify-graph"
LICENSE_URL = "https://creativecommons.org/licenses/by/4.0/"
CREATOR = {"@type": "Organization", "name": "unify-graph", "url": REPO_URL}

# Media type per extension. An unknown extension is an error: decide its type here.
MEDIA_TYPES = {
    ".json": "application/json",
    ".jsonld": "application/ld+json",
    ".jsonl": "application/x-ndjson",
    ".toon": "text/plain",
    ".gexf": "application/gexf+xml",
    ".graphml": "application/graphml+xml",
}

# Optional one-line descriptions (docs/PUBLICATION.md, Resources). A file
# missing here still gets a DataDownload, just without a description.
DESCRIPTIONS = {
    "graph.json": "Entities as nodes with cluster, types and gap/structural metrics; connections as links (node-link JSON)",
    "entities.json": "Full entity records: types, cluster, connections, evidence, external IDs, dates, role",
    "documents.json": "Registered documents: ID, type, date, source, entities mentioned, mirror hashes",
    "flows.json": "Financial flows between entities: amount, currency, type, evidence",
    "analysis.json": "Hop distance, sole connectors, evidence chains, structural measures",
    "insights.json": "Derived findings: top bridges, research priorities, cluster connectivity",
    "report.json": "Gap report: dangling references, missing evidence, undocumented entities, one-way connections",
    "networkx.json": "NetworkX measures: betweenness, PageRank, eigenvector, k-core, communities",
    "graph.toon": "Compact tabular (TOON) form of the graph",
    "graph.gexf": "The graph in GEXF, for Gephi",
    "graph.graphml": "The graph in GraphML",
    "entities.ftm.jsonl": "Entities, documents and links as FollowTheMoney entities, one JSON object per line",
    "wikidata_enriched.json": "Wikidata QIDs and selected statements per entity",
    "irs990_summary.json": "IRS Form 990 totals per foundation and tax year, grants to graph entities, and the registered filing's document ID (IRS public-disclosure records)",
    "context.jsonld": "JSON-LD context mapping terms to Schema.org, Dublin Core and FOAF",
    "linked_data.jsonld": "Documents and financial flows as Schema.org JSON-LD (DigitalDocument, PayAction, DonateAction, MoneyTransfer)",
}

# Per-entity measures in graph.json, as Schema.org PropertyValue (docs/SCHEMA-ORG.md,
# recommendation 7; ticket 75). Each description says what the field counts,
# nothing about what it means for an entity. propertyID is the local term IRI.
VOCAB = "https://unify-graph.github.io/schema/"
MEASURES = [
    ("degree", "Number of other entities the entity is linked to, counting each link once whichever entity's record lists it"),
    ("evidence_count", "Number of evidence citations on the entity's record"),
    ("documented", "True when at least one of the entity's evidence citations is a registered document"),
    ("mention_count", "Value of the entity record's optional mention_count field, a count of mentions recorded in the data; 0 when the record has none"),
    ("gap_count", "Number of data-entry gap categories the entity falls in (no evidence; no other entity's record lists it; no link inside its cluster; tagged FinancialEnabler with no recorded flow); a task for the data"),
]


def variables():
    return [{"@type": "PropertyValue", "name": n, "propertyID": VOCAB + n, "description": d}
            for n, d in MEASURES]


OWNED = ("license", "version", "dateModified", "isAccessibleForFree", "creator", "distribution", "variableMeasured")

BLOCK_RE = re.compile(r'(<script type="application/ld\+json">\n)(.*?)(\n</script>)', re.S)


def read_release(citation_text):
    """(version, date) from CITATION.cff text; raises ValueError if either is absent."""
    def field(key):
        m = re.search(rf'^{re.escape(key)}:\s*"?([^"\n]+?)"?\s*$', citation_text, re.M)
        if not m:
            raise ValueError(f"CITATION.cff has no `{key}:` line")
        return m.group(1)

    version, date = field("version"), field("date-released")
    if not re.fullmatch(r"\d{4}\.\d{2}\.\d{2}", version):
        raise ValueError(f"CITATION.cff version {version!r} is not YYYY.MM.DD")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", date):
        raise ValueError(f"CITATION.cff date-released {date!r} is not YYYY-MM-DD")
    return version, date


def release_download(version):
    tag = f"data-{version}"
    zip_name = f"unify-graph-data-{version}.zip"
    return {
        "@type": "DataDownload",
        "name": zip_name,
        "description": f"Zip of the published data files from GitHub Release {tag} ({REPO_URL}/releases/tag/{tag}), which also carries SHA256SUMS, CITATION.cff, ATTRIBUTION.md and LICENSE",
        "encodingFormat": "application/zip",
        "contentUrl": f"{REPO_URL}/releases/download/{tag}/{zip_name}",
    }


def data_files(data_dir):
    return sorted(p.name for p in Path(data_dir).iterdir() if p.is_file() and not p.name.startswith("."))


def file_download(name):
    ext = Path(name).suffix
    if ext not in MEDIA_TYPES:
        raise ValueError(f"site/data/{name}: no media type for extension {ext!r}; add it to MEDIA_TYPES")
    entry = {"@type": "DataDownload", "name": name}
    if name in DESCRIPTIONS:
        entry["description"] = DESCRIPTIONS[name]
    entry["encodingFormat"] = MEDIA_TYPES[ext]
    entry["contentUrl"] = BASE_URL + name
    return entry


def expected_fields(files, version, date):
    return {
        "license": LICENSE_URL,
        "version": version,
        "dateModified": date,
        "isAccessibleForFree": True,
        "creator": CREATOR,
        "distribution": [file_download(f) for f in files] + [release_download(version)],
        "variableMeasured": variables(),
    }


def extract(html):
    """(match, parsed dict) of the single JSON-LD block; raises ValueError."""
    matches = list(BLOCK_RE.finditer(html))
    if len(matches) != 1:
        raise ValueError(f"expected exactly one application/ld+json block, found {len(matches)}")
    try:
        data = json.loads(matches[0].group(2))
    except json.JSONDecodeError as e:
        raise ValueError(f"JSON-LD does not parse: {e}") from e
    if not isinstance(data, dict):
        raise ValueError("JSON-LD is not an object")
    return matches[0], data


def problems(html, files, citation_text):
    """List of problem strings; empty when the markup is complete and current."""
    try:
        _, data = extract(html)
        version, date = read_release(citation_text)
        want = expected_fields(files, version, date)
    except ValueError as e:
        return [str(e)]

    out = []
    if data.get("@context") not in ("https://schema.org", "https://schema.org/", "http://schema.org"):
        out.append(f"@context is {data.get('@context')!r}, not https://schema.org")
    if data.get("@type") != "Dataset":
        out.append(f"@type is {data.get('@type')!r}, not Dataset")
    for key in ("name", "description", "url"):
        if not data.get(key):
            out.append(f"missing {key}")

    listed = {}
    for d in data.get("distribution") or []:
        url = d.get("contentUrl", "") if isinstance(d, dict) else ""
        if url.startswith(BASE_URL):
            listed[url[len(BASE_URL):]] = d
    for f in files:
        if f not in listed:
            out.append(f"site/data/{f} is not in the Dataset distribution")
    for f in sorted(set(listed) - set(files)):
        out.append(f"distribution lists {f}, which site/data does not have")

    for key in OWNED:
        if data.get(key) != want[key]:
            out.append(f"{key} is stale or missing (run: python3 -I scripts/dataset_markup.py --fix)")
    return out


def render(html, files, citation_text):
    """html with the owned fields rewritten; other fields keep their order and values."""
    match, data = extract(html)
    version, date = read_release(citation_text)
    want = expected_fields(files, version, date)
    new = {}
    for key, value in data.items():
        if key in OWNED:
            continue
        new[key] = value
        if key == "url":  # owned fields go after url, in OWNED order
            new.update(want)
    for key in OWNED:
        new.setdefault(key, want[key])
    body = json.dumps(new, indent=2, ensure_ascii=False)
    return html[:match.start(2)] + body + html[match.end(2):]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--fix", action="store_true", help="rewrite the owned fields in site/index.html")
    ap.add_argument("--index", type=Path, default=INDEX)
    ap.add_argument("--data-dir", type=Path, default=DATA_DIR)
    ap.add_argument("--citation", type=Path, default=CITATION)
    args = ap.parse_args(argv)

    if not args.data_dir.is_dir() or not data_files(args.data_dir):
        print(f"dataset-markup: {args.data_dir} is empty or missing; run `just build` first", file=sys.stderr)
        return 1
    files = data_files(args.data_dir)
    html = args.index.read_text(encoding="utf-8")
    citation_text = args.citation.read_text(encoding="utf-8")

    if args.fix:
        try:
            new_html = render(html, files, citation_text)
        except ValueError as e:
            print(f"dataset-markup: {e}", file=sys.stderr)
            return 1
        if new_html != html:
            args.index.write_text(new_html, encoding="utf-8")
            print(f"dataset-markup: rewrote {args.index.name} ({len(files)} files)")
        html = new_html

    found = problems(html, files, citation_text)
    for p in found:
        print(f"dataset-markup: {p}", file=sys.stderr)
    if found:
        return 1
    print(f"dataset-markup: ok, {len(files)} site/data files + release zip in the Dataset markup")
    return 0


if __name__ == "__main__":
    sys.exit(main())
