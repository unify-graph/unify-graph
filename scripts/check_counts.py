#!/usr/bin/env python3
"""Check published figures in site/*.html and README.md against the CUE data.

Usage:
    python3 -I scripts/check_counts.py          # report; exit 1 on any mismatch
    python3 -I scripts/check_counts.py --fix    # rewrite stale figures in place
    python3 -I scripts/check_counts.py -v       # also list ignored figures

Ground truth comes from a single `cue export` of the repo root. Every figure
found in the scanned files ends up in exactly one bucket:

  checked   tied to a metric below; a mismatch is an error (exit 1)
  warned    a percentage on an evidence line (the retired
            evidence_coverage_pct; quote the documented share instead), a
            NetworkX figure when .venv is absent (see below), or a figure no
            rule claims; printed with file:line, never fails the run
  ignored   not about this graph (other projects' sizes, date ranges);
            counted in the summary, listed with -v

Metrics (all from CUE):
  entities              len(graph.nodes)
  connections           len(graph.links)
  one_way               report.summary.unidirectional_connections:
                        connections whose target lists no connection back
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
  connection_pairs      report.summary.connection_pairs: unordered pairs
                        {A, B} where A lists B or B lists A (ticket 76)
  unevidenced_connections
                        report.summary.unevidenced_connections: pairs whose
                        connection_details cite no registered document in
                        either direction

NetworkX metrics (from site/data/networkx.json, written by
scripts/analyze.py during `just build`; ticket 45). Checked only when .venv
exists, because build.sh skips analyze.py without it; then a missing
networkx.json, or one whose nodes/edges differ from the CUE graph, is an
error (run `just build`). Without .venv these figures are warnings.
  nx_communities        len(communities), greedy modularity (deterministic:
                        no random seed involved, see analyze.py)
  nx_mismatch           entities whose manual cluster differs from the most
                        common cluster in their community (the rule behind
                        the "cluster/community mismatches" legend in
                        site/index.html; ties go to the cluster seen first in
                        networkx.json node order)
  nx_c0_size            members of community 0 (the largest)
  nx_c0_clusters        distinct manual clusters among them
  nx_c0_top             members of the largest single cluster among them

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
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILES = sorted((ROOT / "site").glob("*.html")) + [ROOT / "README.md"]

CUE_EXPR = """{
  n_entities: len(graph.nodes)
  n_connections: len(graph.links)
  n_one_way: report.summary.unidirectional_connections
  n_clusters: len(report.coverage.clusters)
  n_wikidata: len([for k, e in entities if e.external_ids.wikidata != _|_ {k}])
  n_sole: analysis.sole_connectors.count
  reach: analysis.hop_distance.from_epstein.reachability
  n_documented: len([for k, e in entities if e.documented {k}])
  n_documents: len(documents)
  n_pairs: report.summary.connection_pairs
  n_unevidenced: report.summary.unevidenced_connections
  n_duggan_docs: len([for k, d in documents if d.source == "DOJ EFTA via DugganUSA" {k}])
  node_clusters: {for n in graph.nodes {(n.id): n.cluster}}
  link_pairs: [for l in graph.links {[l.source, l.target]}]
}"""
NX_FILE = ROOT / "site" / "data" / "networkx.json"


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
    metrics = {
        "entities": d["n_entities"],
        "connections": d["n_connections"],
        "one_way": d["n_one_way"],
        "clusters": d["n_clusters"],
        "wikidata": d["n_wikidata"],
        "sole_connector_pairs": d["n_sole"],
        "hop1_pct": round(100 * r["hop_1"] / total) if total else 0,
        "beyond_hop1": total - r["hop_0"] - r["hop_1"],
        "documented": d["n_documented"],
        "documents": d["n_documents"],
        "duggan_docs": d["n_duggan_docs"],
        "connection_pairs": d["n_pairs"],
        "unevidenced_connections": d["n_unevidenced"],
    }
    nx_metrics = load_nx_metrics(d["node_clusters"], d["link_pairs"])
    if nx_metrics:
        metrics.update(nx_metrics)
    return metrics


def load_nx_metrics(clusters, link_pairs):
    """NetworkX figures from networkx.json, or None without .venv (build.sh
    then skips analyze.py, so there is nothing to check against)."""
    if not (ROOT / ".venv").is_dir():
        return None
    rel = NX_FILE.relative_to(ROOT)
    stale = "run `just build` (build.sh runs scripts/analyze.py)"
    if not NX_FILE.is_file():
        sys.exit(f"check_counts: {rel} missing; {stale}")
    nx = json.loads(NX_FILE.read_text(encoding="utf-8"))
    # analyze.py builds an undirected nx.Graph from graph.links: one edge per
    # unordered pair, a self-loop counted once.
    edges = len({frozenset(p) for p in link_pairs})
    if set(nx["nodes"]) != set(clusters) or nx["meta"]["edges"] != edges:
        sys.exit(f"check_counts: {rel} is stale ({len(nx['nodes'])} nodes, "
                 f"{nx['meta']['edges']} edges; CUE has {len(clusters)}, {edges}); {stale}")
    members = {}
    # Community -1 is "none": the hub and the entities linked only to it
    # (communities are detected with the hub removed). They are not counted
    # as mismatches.
    for node, attrs in nx["nodes"].items():
        if attrs["community"] >= 0:
            members.setdefault(attrs["community"], []).append(node)
    # Counter keeps first-seen order and most_common sorts stably, so ties
    # resolve like the stable sort in site/index.html's updateLegend.
    top = {c: Counter(clusters[m] for m in ms).most_common(1)[0][0]
           for c, ms in members.items()}
    mismatch = sum(clusters[n] != top[a["community"]] for n, a in nx["nodes"].items()
                   if a["community"] >= 0)
    c0 = Counter(clusters[m] for m in nx["communities"][0]["members"]) if nx["communities"] else Counter()
    return {
        "nx_communities": len(nx["communities"]),
        "nx_mismatch": mismatch,
        "nx_c0_size": sum(c0.values()),
        "nx_c0_clusters": len(c0),
        "nx_c0_top": max(c0.values(), default=0),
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
    r"(?P<one_way>\d+) of the (?P<connections>\d+) connections are one-way",
    r"(?P<unevidenced_connections>\d+) of the (?P<connection_pairs>\d+) connected pairs",
]

# NetworkX figures: checked when the nx_* metrics loaded (.venv present),
# warned otherwise.
NX_RULES = [
    r"(?P<nx_mismatch>\d+)/(?P<entities>\d+) entities (?:structurally belong|mismatch)",
    r"(?P<nx_communities>\d+) communities",
    r"Community 0 alone spans (?P<nx_c0_size>\d+) entities across (?P<nx_c0_clusters>\d+) clusters",
    r"no one cluster holds more than (?P<nx_c0_top>\d+) of them",
]

EVIDENCE_PCT = ("evidence percentage: report.summary.evidence_coverage_pct "
                "counts dangling evidence keys and is not published (ticket 14); "
                "quote the documented share (metric `documented`) instead")
NETWORKX = ("NetworkX output (scripts/analyze.py -> site/data/networkx.json), "
            "not checked without .venv")

# Warned figures: (regex, reason). The whole match is reported.
# A "(?i)evidence" line filter applies to percentages: any percentage on a line
# that talks about evidence is probably the retired coverage figure.
EVIDENCE_LINE = re.compile(r"evidence", re.I)
WARN_RULES = [
    (r"\b\d+(?:\.\d+)?%", EVIDENCE_PCT),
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
    have_nx = "nx_communities" in metrics
    check_rules = CHECK_RULES + (NX_RULES if have_nx else [])
    warn_rules = WARN_RULES + ([] if have_nx else [(r, NETWORKX) for r in NX_RULES])
    data_count_keys = {"communities": "nx_communities"}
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
                key = data_count_keys.get(m.group("key"), m.group("key"))
                if key in metrics:
                    check(m.start("val"), m.end("val"), key, m.group("val"))
                else:
                    taken.append(m.span("val"))
                    warnings.append(f'{rel}:{n}: data-count="{m.group("key")}" fallback '
                                    f'{m.group("val")}: {NETWORKX if key == "nx_communities" else "no CUE metric"}; '
                                    f"rendered from data at runtime")
            for rule in check_rules:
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
            for rule, reason in warn_rules:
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
