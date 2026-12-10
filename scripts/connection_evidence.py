#!/usr/bin/env python3
"""Candidate document citations for unevidenced connections (ticket 76).

A connection is an unordered pair {A, B} of defined entities where A lists B
or B lists A in `connections`. It is unevidenced when neither direction's
`connection_details` cites a registered document
(`report.unevidenced_connections`, validate.cue). This script reads that
list from `cue export` and maintains connection_evidence_review.cue:

  python3 -I scripts/connection_evidence.py            # --propose (default)
  python3 -I scripts/connection_evidence.py --apply
  python3 -I scripts/connection_evidence.py --check    # exit 1 if --propose would change the file

--propose lists, for every unevidenced pair (lo < hi), each registered
document whose `mentions` include both entities, ranked by doc_type (RANK
below; within efta_release the DugganUSA-generated stubs go last), then
doc_id. Every candidate carries `decision`: "pending", "accept" or
"reject". A reviewer edits only `decision`. Reruns keep every decision; a
pair with a decided candidate stays listed after it gains evidence. Pending
candidates of a pair that gained evidence elsewhere are dropped. The output
depends only on the data, so a second run is a no-op.

--apply rebuilds `connection_evidence_applied` from the accepted candidates,
which validate.cue merges into `entities.<A>.connection_details.<B>.evidence`
with the strength in STRENGTH. It writes A -> B only where A lists B in
`connections` (if both directions do, the one that already has a
connection_details entry, else lo -> hi); it skips a document already cited
on that detail, and never writes `confidence`. Candidate lists are left as
they are.

Stdlib only; runs under `python3 -I`.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REVIEW_FILE = "connection_evidence_review.cue"

# Ranking: earlier is stronger. Every #Document doc_type is listed.
RANK = [
    "court_filing", "financial_record", "investment_record", "deposition",
    "report", "fbi_report", "grand_jury_transcript", "grand_jury_exhibit",
    "flight_log", "email", "text_message", "photograph", "registry_record",
    "efta_release", "unknown",
]
# doc_type -> #EvidenceStrength written on an accepted citation.
STRENGTH = {
    "court_filing": "court_filing",
    "financial_record": "financial_record",
    "investment_record": "financial_record",
    "deposition": "testimonial",
    "grand_jury_transcript": "testimonial",
    "report": "documentary",
    "fbi_report": "documentary",
    "grand_jury_exhibit": "documentary",
    "registry_record": "documentary",
    "flight_log": "flight_log",
    "email": "email",
    "text_message": "text_message",
    "photograph": "photograph",
    "efta_release": "documentary",
    "unknown": "unverified",
}
DUGGAN_SOURCE = "DOJ EFTA via DugganUSA"
DECISIONS = ("pending", "accept", "reject")

CUE_EXPR = """{
  U: [for d in report.unevidenced_connections.details {[d.entity_a, d.entity_b]}]
  E: {for k, e in entities {(k): {
    connections: e.connections
    details: {if e.connection_details != _|_ {for b, d in e.connection_details {
      (b): {if d.evidence != _|_ {d.evidence}}}}}
  }}}
  D: {for k, d in documents {(k): {
    doc_type: d.doc_type
    duggan: d.source != _|_ && d.source == "%s"
    mentions: [for m, _ in d.mentions {m}]
  }}}
  R: connection_evidence_review
  A: connection_evidence_applied
}""" % DUGGAN_SOURCE

HEADER = f"""\
// HAND-CURATED: reviewer decisions; candidate lists and applied citations are written by scripts/connection_evidence.py.
// Candidate citations for unevidenced connections (ticket 76).
//
// connection_evidence_review: per connected pair (lo < hi) with no registered
// document cited on either direction's connection_details, the registered
// documents whose `mentions` include both entities, strongest doc_type first.
// Reviewers set `decision` to "accept" or "reject" and change nothing else:
// `python3 -I scripts/connection_evidence.py` rewrites this file and keeps
// every decision. A pair with no candidates is listed as [].
//
// connection_evidence_applied: rebuilt from the accepted candidates by
// `python3 -I scripts/connection_evidence.py --apply`; validate.cue merges it
// into connection_details.<B>.evidence. Strength by doc_type: court_filing ->
// court_filing; financial_record, investment_record -> financial_record;
// deposition, grand_jury_transcript -> testimonial; report, fbi_report,
// grand_jury_exhibit, registry_record, efta_release -> documentary; flight_log,
// email, text_message, photograph -> same name; unknown -> unverified.
// It never sets `confidence` and never adds a connection.
package creeps
"""

IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def cue_cmd():
    if shutil.which("mise"):
        return ["mise", "exec", "--", "cue"]
    if shutil.which("cue"):
        return ["cue"]
    sys.exit("connection_evidence: neither `mise` nor `cue` found on PATH")


def load(root: Path = ROOT) -> dict:
    proc = subprocess.run(cue_cmd() + ["export", "-e", CUE_EXPR, "."],
                          cwd=root, capture_output=True, text=True)
    if proc.returncode != 0:
        sys.exit(f"connection_evidence: cue export failed:\n{proc.stderr}")
    return json.loads(proc.stdout)


def rank_key(doc_id: str, doc: dict):
    t = doc["doc_type"]
    return (RANK.index(t) if t in RANK else len(RANK), bool(doc.get("duggan")), doc_id)


def propose(unevidenced, documents, old_review):
    """New review {lo: {hi: [candidate]}} from the unevidenced pairs, the
    document registry and the previous review (whose decisions are kept)."""
    decided = {}
    pairs = {tuple(sorted(p)) for p in unevidenced}
    for a, m in old_review.items():
        for b, cands in m.items():
            for c in cands:
                if c.get("decision", "pending") != "pending":
                    decided[(a, b, c["doc_id"])] = c["decision"]
                    pairs.add((a, b))
    by_entity = {}
    for doc_id, doc in documents.items():
        for e in doc["mentions"]:
            by_entity.setdefault(e, set()).add(doc_id)
    review = {}
    for a, b in sorted(pairs):
        ids = by_entity.get(a, set()) & by_entity.get(b, set())
        ids |= {d for (x, y, d) in decided if (x, y) == (a, b) and d in documents}
        cands = [{"doc_id": d, "doc_type": documents[d]["doc_type"],
                  "decision": decided.get((a, b, d), "pending")}
                 for d in sorted(ids, key=lambda d: rank_key(d, documents[d]))]
        review.setdefault(a, {})[b] = cands
    return review


def apply(review, entities, old_applied):
    """{A: {B: {doc_id: strength}}} from the accepted candidates. Cited keys
    already on the detail (other than those this overlay added) are skipped,
    as are pairs with no connection in either direction."""
    applied = {}
    skipped = []
    for a in sorted(review):
        for b in sorted(review[a]):
            accepted = [c for c in review[a][b] if c["decision"] == "accept"]
            if not accepted:
                continue
            dirs = [(x, y) for x, y in ((a, b), (b, a))
                    if y in entities.get(x, {}).get("connections", {})]
            if not dirs:
                skipped.append(f"{a}/{b}: no connection in either direction")
                continue
            with_detail = [(x, y) for x, y in dirs if y in entities[x].get("details", {})]
            src, dst = (with_detail or dirs)[0]
            own = set(old_applied.get(src, {}).get(dst, {}))
            existing = set(entities[src].get("details", {}).get(dst, [])) - own
            for c in accepted:
                if c["doc_id"] in existing:
                    skipped.append(f"{src}/{dst}: {c['doc_id']} already cited")
                    continue
                applied.setdefault(src, {}).setdefault(dst, {})[c["doc_id"]] = STRENGTH.get(c["doc_type"], "unverified")
    return applied, skipped


def key(s: str) -> str:
    return s if IDENT.match(s) else json.dumps(s)


def render(review, applied) -> str:
    out = [HEADER, "connection_evidence_review: {"]
    for a in sorted(review):
        for b in sorted(review[a]):
            cands = review[a][b]
            if not cands:
                out.append(f"\t{key(a)}: {key(b)}: []")
                continue
            out.append(f"\t{key(a)}: {key(b)}: [")
            for c in cands:
                out.append(f"\t\t{{doc_id: {json.dumps(c['doc_id'])}, doc_type: "
                           f"{json.dumps(c['doc_type'])}, decision: {json.dumps(c['decision'])}}},")
            out.append("\t]")
    out.append("}")
    out.append("")
    if not applied:
        out.append("connection_evidence_applied: {}")
    else:
        out.append("connection_evidence_applied: {")
        for a in sorted(applied):
            for b in sorted(applied[a]):
                ev = ", ".join(f"{json.dumps(d)}: {json.dumps(s)}"
                               for d, s in sorted(applied[a][b].items()))
                out.append(f"\t{key(a)}: {key(b)}: {{{ev}}}")
        out.append("}")
    return "\n".join(out) + "\n"


def stats(review, unevidenced):
    """Counts for the ticket: unevidenced pairs with >= 1 candidate, by best doc_type."""
    best = {}
    for a, b in (tuple(sorted(p)) for p in unevidenced):
        cands = review.get(a, {}).get(b, [])
        if cands:
            t = cands[0]["doc_type"]
            best[t] = best.get(t, 0) + 1
    return sum(best.values()), dict(sorted(best.items(), key=lambda kv: RANK.index(kv[0]) if kv[0] in RANK else 99))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--propose", action="store_true", help="refresh candidate lists (default)")
    g.add_argument("--apply", action="store_true", help="rebuild connection_evidence_applied from accepted candidates")
    g.add_argument("--check", action="store_true", help="exit 1 if --propose would change the file")
    args = ap.parse_args(argv)

    d = load()
    path = ROOT / REVIEW_FILE
    old = path.read_text(encoding="utf-8") if path.exists() else ""
    if args.apply:
        applied, skipped = apply(d["R"], d["E"], d["A"])
        for s in skipped:
            print(f"skipped: {s}")
        text = render(d["R"], applied)
        n = sum(len(v) for m in applied.values() for v in m.values())
        print(f"applied {n} citation(s) on {sum(len(m) for m in applied.values())} connection(s)")
    else:
        review = propose(d["U"], d["D"], d["R"])
        text = render(review, d["A"])
        n_cand, best = stats(review, d["U"])
        n_total = sum(len(v) for m in review.values() for v in m.values())
        print(f"unevidenced pairs: {len(d['U'])}; with >= 1 candidate: {n_cand}; "
              f"candidates listed: {n_total}")
        print("best doc_type: " + ", ".join(f"{t}={n}" for t, n in best.items()))
    if text == old:
        print(f"{REVIEW_FILE}: unchanged")
        return 0
    if args.check:
        print(f"{REVIEW_FILE}: stale; run `python3 -I scripts/connection_evidence.py`")
        return 1
    path.write_text(text, encoding="utf-8")
    print(f"{REVIEW_FILE}: written")
    return 0


if __name__ == "__main__":
    sys.exit(main())
