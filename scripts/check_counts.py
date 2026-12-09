#!/usr/bin/env python3
"""Check published figures in site/*.html and README.md against the CUE data.

Usage:
    python3 -I scripts/check_counts.py          # report; exit 1 on any mismatch
    python3 -I scripts/check_counts.py --fix    # rewrite stale figures in place
    python3 -I scripts/check_counts.py -v       # also list ignored figures

Ground truth comes from a single `cue export` of the repo root. Every figure
found in the scanned files ends up in exactly one bucket:

  checked   tied to a metric below; a mismatch is an error (exit 1)
  warned    a figure the CUE data can't produce (NetworkX output), or a
            percentage on an evidence line (the retired evidence_coverage_pct;
            quote the documented share instead); printed with file:line,
            never fails the run
  ignored   not about this graph (other projects' sizes, date ranges);
            counted in the summary, listed with -v

Metrics (all from CUE):
  entities              len(graph.nodes)
  connections           len(graph.links)
  clusters              manual clusters with at least one entity,
                        len(report.coverage.clusters). cluster_taxonomy also
                        defines empty ones (unclassified, intelligence), which
                        aren't counted.
  wikidata              entities with external_ids.wikidata
  sole_connector_pairs  analysis.sole_connectors.count
  hop1_pct              round(100 * hop_1 / total_reachable), hop distance
                        from Epstein
  beyond_hop1           total_reachable - hop_0 - hop_1 (entities reached
                        only through an intermediary)
  documented            entities whose derived `documented` flag is true
                        (ADR-007: an evidence key resolves to a registered
                        document)
  documents             registered documents, len(documents)
  duggan_docs           registered documents generated from DugganUSA
                        citations (documents_generated.cue, source
                        "DOJ EFTA via DugganUSA"); stubs, not reviewed

In site/index.html, figures wrapped in <span data-count="KEY">N</span> are
filled at runtime from site/data/*.json; this script checks the literal
fallback N against the same KEY.

Stdlib only; runs under `python3 -I`.
"""

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILES = sorted((ROOT / "site").glob("*.html")) + [ROOT / "README.md"]

CUE_EXPR = """{
  n_entities: len(graph.nodes)
  n_connections: len(graph.links)
  n_clusters: len(report.coverage.clusters)
  n_wikidata: len([for k, e in entities if e.external_ids.wikidata != _|_ {k}])
  n_sole: analysis.sole_connectors.count
  reach: analysis.hop_distance.from_epstein.reachability
  n_documented: len([for k, e in entities if e.documented {k}])
  n_documents: len(documents)
  n_duggan_docs: len([for k, d in documents if d.source == "DOJ EFTA via DugganUSA" {k}])
}"""


def cue_cmd():
    cue = shutil.which("cue")
    if cue:
        return [cue]
    if shutil.which("mise"):
        return ["mise", "exec", "--", "cue"]
    sys.exit("check_counts: neither `cue` nor `mise` found on PATH")


def load_metrics():
    proc = subprocess.run(
        cue_cmd() + ["export", "-e", CUE_EXPR, "./..."],
        cwd=ROOT, capture_output=True, text=True,
    )
    if proc.returncode != 0:
        sys.exit(f"check_counts: cue export failed:\n{proc.stderr}")
    d = json.loads(proc.stdout)
    r = d["reach"]
    total = r["total_reachable"]
    return {
        "entities": d["n_entities"],
        "connections": d["n_connections"],
        "clusters": d["n_clusters"],
        "wikidata": d["n_wikidata"],
        "sole_connector_pairs": d["n_sole"],
        "hop1_pct": round(100 * r["hop_1"] / total) if total else 0,
        "beyond_hop1": total - r["hop_0"] - r["hop_1"],
        "documented": d["n_documented"],
        "documents": d["n_documents"],
        "duggan_docs": d["n_duggan_docs"],
    }


# Checked figures: each named group is a metric. First match claims the span.
CHECK_RULES = [
    r"(?P<entities>\d+) entities, (?P<connections>\d+) connections(?: across (?P<clusters>\d+) clusters)?",
    r"(?P<entities>\d+) (?:hand-curated|curated) entities",
    r"(?P<entities>\d+) \(typed, curated\)",
    r"(?P<entities>\d+) entities modeled",
    r"Loading (?P<entities>\d+) entities",
    r"(?P<wikidata>\d+)/(?P<entities>\d+) (?:entities linked to )?Wikidata QIDs",
    r"(?P<wikidata>\d+)/(?P<entities>\d+) QIDs",
    r"Wikidata QIDs for (?P<wikidata>\d+)/(?P<entities>\d+) entities",
    r"(?P<wikidata>\d+) QIDs \(entity reconciliation\)",
    r"vs\. (?P<clusters>\d+) manual clusters",
    r"(?P<sole_connector_pairs>\d+) cluster pairs depend on a single",
    r"(?P<hop1_pct>\d+)% of entities are 1 hop away",
    r"connect the remaining (?P<beyond_hop1>\d+)",
    r"(?P<documented>\d+)/(?P<entities>\d+) entities (?:are )?documented",
    r"(?P<duggan_docs>\d+) of (?:the )?(?P<documents>\d+) registered documents",
]

EVIDENCE_PCT = ("evidence percentage: report.summary.evidence_coverage_pct "
                "counts dangling evidence keys and is not published (ticket 14); "
                "quote the documented share (metric `documented`) instead")
NETWORKX = ("NetworkX output (scripts/analyze.py -> site/data/networkx.json), "
            "not computable from CUE")

# Warned figures: (regex, reason). The whole match is reported.
# A "(?i)evidence" line filter applies to percentages: any percentage on a line
# that talks about evidence is probably the retired coverage figure.
EVIDENCE_LINE = re.compile(r"evidence", re.I)
WARN_RULES = [
    (r"\b\d+(?:\.\d+)?%", EVIDENCE_PCT),
    (r"\b\d+/\d+ entities (?:structurally belong|mismatch)", NETWORKX),
    (r"\b\d+ communities", NETWORKX),
    (r"Community \d+ alone spans \d+ entities across \d+ clusters", NETWORKX),
]

# Ignored figures: (regex, reason).
IGNORE_RULES = [
    (r"\b47 entities to (?:86,000|1\.5M nodes)", "other projects' scale"),
    (r"\b1\.5M (?:extracted )?nodes", "other projects' scale"),
    (r"\b(?:19|20)\d\d/(?:19|20)\d\d\b", "date range"),
]

# Anything that looks like a graph figure and no rule above claimed.
CATCH_ALL = re.compile(
    r"\b\d+/\d+\b"
    r"|\b\d[\d,]*\s+(?:hand-curated\s+|curated\s+|manual\s+)?"
    r"(?:entities|connections|clusters|communities|QIDs|cluster pairs|nodes|"
    r"(?:registered\s+)?documents)\b"
    r"|\b\d+(?:\.\d+)?% of entities"
)
DATA_COUNT = re.compile(r'data-count="(?P<key>\w+)">(?P<val>\d+)<')
SCRIPT_OPEN = re.compile(r"<(script|style)\b([^>]*)>", re.I)


def scannable_lines(path):
    """Yield (lineno, line, scan) for each line. HTML <script>/<style> bodies
    are skipped, except JSON-LD, which crawlers read."""
    lines = path.read_text(encoding="utf-8").splitlines(keepends=True)
    in_block = None
    for i, line in enumerate(lines, 1):
        if path.suffix != ".html":
            yield i, line, True
            continue
        if in_block:
            if f"</{in_block}" in line.lower():
                in_block = None
            yield i, line, False
            continue
        m = SCRIPT_OPEN.search(line)
        if m and f"</{m.group(1).lower()}" not in line.lower():
            if "ld+json" not in m.group(2):
                in_block = m.group(1).lower()
        yield i, line, True


def overlaps(span, taken):
    return any(span[0] < e and s < span[1] for s, e in taken)


def scan(metrics):
    """Return (errors, warnings, ignored, fixes). fixes maps path ->
    {lineno: [(start, end, new)]}."""
    errors, warnings, ignored = [], [], []
    fixes = {}
    for path in FILES:
        rel = path.relative_to(ROOT)
        for n, line, ok in scannable_lines(path):
            if not ok:
                continue
            taken = []

            def check(start, end, key, said):
                taken.append((start, end))
                want = metrics[key]
                if int(said) != want:
                    errors.append(f"{rel}:{n}: says {said} ({key}), data says {want}")
                    fixes.setdefault(path, {}).setdefault(n, []).append((start, end, str(want)))

            for m in DATA_COUNT.finditer(line):
                key = m.group("key")
                if key in metrics:
                    check(m.start("val"), m.end("val"), key, m.group("val"))
                else:
                    taken.append(m.span("val"))
                    warnings.append(f'{rel}:{n}: data-count="{key}" fallback '
                                    f'{m.group("val")}: {NETWORKX if key == "communities" else "no CUE metric"}; '
                                    f"rendered from data at runtime")
            for rule in CHECK_RULES:
                for m in re.finditer(rule, line):
                    if overlaps(m.span(), taken):
                        continue
                    for key, val in m.groupdict().items():
                        if val is not None:
                            check(m.start(key), m.end(key), key, val)
                    taken.append(m.span())
            for rule, reason in IGNORE_RULES:
                for m in re.finditer(rule, line):
                    if not overlaps(m.span(), taken):
                        taken.append(m.span())
                        ignored.append(f"{rel}:{n}: {m.group(0)!r} ({reason})")
            for rule, reason in WARN_RULES:
                if reason is EVIDENCE_PCT and not EVIDENCE_LINE.search(line):
                    continue
                for m in re.finditer(rule, line):
                    if not overlaps(m.span(), taken):
                        taken.append(m.span())
                        warnings.append(f"{rel}:{n}: {m.group(0).strip()!r}: {reason}")
            for m in CATCH_ALL.finditer(line):
                if not overlaps(m.span(), taken):
                    taken.append(m.span())
                    warnings.append(f"{rel}:{n}: {m.group(0)!r}: no rule ties this figure to data")
    return errors, warnings, ignored, fixes


def apply_fixes(fixes):
    for path, by_line in fixes.items():
        lines = path.read_text(encoding="utf-8").splitlines(keepends=True)
        for n, edits in by_line.items():
            line = lines[n - 1]
            for start, end, new in sorted(edits, reverse=True):
                line = line[:start] + new + line[end:]
            lines[n - 1] = line
        path.write_text("".join(lines), encoding="utf-8")
        print(f"fixed {sum(len(e) for e in by_line.values())} figure(s) in {path.relative_to(ROOT)}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--fix", action="store_true", help="rewrite stale figures in place")
    ap.add_argument("-v", "--verbose", action="store_true", help="list ignored figures")
    args = ap.parse_args()

    metrics = load_metrics()
    errors, warnings, ignored, fixes = scan(metrics)
    if args.fix and fixes:
        apply_fixes(fixes)
        errors, warnings, ignored, fixes = scan(metrics)

    print("data: " + ", ".join(f"{k}={v}" for k, v in metrics.items()))
    for w in warnings:
        print(f"warning: {w}")
    if args.verbose:
        for i in ignored:
            print(f"ignored: {i}")
    for e in errors:
        print(e)
    print(f"{len(errors)} mismatch(es), {len(warnings)} warning(s), "
          f"{len(ignored)} ignored (not about this graph; -v lists them)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
