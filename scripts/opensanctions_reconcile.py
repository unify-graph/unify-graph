#!/usr/bin/env python3
"""OpenSanctions reconciliation against a self-hosted yente.

Rebuilds opensanctions_ids.cue under the policy in reconcile_common.py:

  1. reconcile_review.opensanctions `confirmed` wins; `rejected` IDs are never
     used; `none` means no ID.
  2. An ID already in opensanctions_ids.cue is kept.
  3. Otherwise, if the entity has a Wikidata QID and yente holds that exact
     entity (its id or referents), and the names and birth years agree, that
     ID is added.
  4. Anything else (name-only hits, ties, name or birth-year conflicts) goes
     to the review queue in scripts/opensanctions_results.json. It is never
     written to the overlay: name scores tie at 1.00 for namesakes
     (Donald Trump / Donald Trump Jr.), so a score is not an identification.

The write is refused if it would change or drop an accepted ID without a
reconcile_review entry. --out-dir writes both outputs elsewhere instead
(dry run), reporting guard problems rather than failing.

Usage:
  just opensanctions                      (checks yente-ready first)
  python3 scripts/opensanctions_reconcile.py --out-dir /tmp/os-dry
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _match  # noqa: E402
import reconcile_common as rc  # noqa: E402

SOURCE = "opensanctions"
YENTE = os.environ.get("YENTE_URL", "http://localhost:8000").rstrip("/")
MIN_SCORE = 0.7
TIE_MARGIN = 0.02
UA = "unify-graph/1.0 (entity reconciliation)"

RESULTS_FILE = rc.REPO_ROOT / "scripts" / "opensanctions_results.json"
CUE_OVERLAY = rc.REPO_ROOT / "opensanctions_ids.cue"

ORG_TYPES = {"Organization", "Company", "ShellCompany", "Trust", "Fund",
             "LawFirm", "Bank", "FinancialInstitution", "Foundation", "School"}


def determine_schema(entity: Dict[str, Any]) -> str:
    t = entity.get("@type", {})
    keys = set(t) if isinstance(t, (dict, list)) else {t}
    return "Organization" if keys & ORG_TYPES else "Person"


def _http_json(url: str, payload: Optional[dict] = None) -> Optional[dict]:
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method="POST" if data else "GET",
                                 headers={"User-Agent": UA, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            return json.loads(resp.read())
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise


def get_entity(os_id: str) -> Optional[dict]:
    return _http_json(f"{YENTE}/entities/{urllib.parse.quote(os_id)}")


def candidate_names(rec: dict) -> List[str]:
    p = rec.get("properties", {})
    return [rec.get("caption", "")] + p.get("name", []) + p.get("alias", []) + p.get("weakAlias", [])


def record_mismatch(entity: dict, rec: dict) -> Optional[str]:
    """Describe a yente record whose name or birth year disagrees, else None."""
    births = rec.get("properties", {}).get("birthDate", [])
    if not rc.names_agree(entity["name"], candidate_names(rec)):
        return f"{rec.get('caption')!r} (name differs)"
    if rc.years_conflict(entity.get("birth_date"), births):
        return f"{rec.get('caption')!r} (born {births}, entity {entity.get('birth_date')})"
    return None


def exact_qid_match(entity: dict, qid: str) -> tuple[Optional[str], Optional[str]]:
    """(os_id, problem). os_id set only for a clean exact match."""
    rec = get_entity(qid)
    if rec is None:
        return None, "qid-not-in-index"
    if rec["id"] != qid and qid not in rec.get("referents", []):
        return None, f"qid-resolved-elsewhere:{rec['id']}"
    if not rc.names_agree(entity["name"], candidate_names(rec)):
        return None, f"name-mismatch:{rec.get('caption')}"
    if rc.years_conflict(entity.get("birth_date"), rec.get("properties", {}).get("birthDate", [])):
        return None, f"birth-year-mismatch:{rec.get('properties', {}).get('birthDate')}"
    return rec["id"], None


def name_candidates(entity: dict, schema: str, rejected: set) -> List[dict]:
    # Name + aliases (scripts/_match.py). Widens the review queue only; the
    # tie and birth-year flags below still apply to every candidate.
    props: Dict[str, List[str]] = {"name": _match.entity_names(entity)}
    if entity.get("birth_date") and schema == "Person":
        props["birthDate"] = [entity["birth_date"]]
    resp = _http_json(f"{YENTE}/match/default",
                      {"queries": {"q": {"schema": schema, "properties": props}}})
    results = (resp or {}).get("responses", {}).get("q", {}).get("results", [])
    out = []
    for r in results:
        if r["id"] in rejected or r.get("score", 0) < MIN_SCORE:
            continue
        out.append({
            "id": r["id"],
            "caption": r.get("caption"),
            "score": round(r.get("score", 0), 3),
            "datasets": r.get("datasets", []),
            "birthDate": r.get("properties", {}).get("birthDate", []),
        })
    return out[:3]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out-dir", type=Path, help="dry run: write outputs here instead of the repo")
    args = ap.parse_args()

    entities = rc.load_entities()
    reviews = rc.load_review(SOURCE)
    old = rc.accepted_ids(entities, SOURCE)

    final: Dict[str, str] = {}
    how: Dict[str, str] = {}
    queue: Dict[str, dict] = {}
    warnings: List[str] = []

    print(f"Reconciling {len(entities)} entities against OpenSanctions (yente)...\n", file=sys.stderr)
    for k in sorted(entities):
        e = entities[k]
        r = reviews.get(k, {})
        rejected = set((r.get("rejected") or {}).keys())
        current = old.get(k)
        qid = (e.get("external_ids") or {}).get("wikidata")
        schema = determine_schema(e)

        # Sanity-check the entity's Wikidata QID itself while yente is at hand.
        if qid:
            wd_rec = get_entity(qid)
            if wd_rec is not None and wd_rec["id"] == qid:
                mismatch = record_mismatch(e, wd_rec)
                if mismatch:
                    warnings.append(f"{k}: Wikidata QID {qid} looks like {mismatch} — check external_ids.cue")

        found, problem = None, None
        if not r.get("confirmed") and not r.get("none") and not (current and current not in rejected):
            if qid and qid not in rejected:
                found, problem = exact_qid_match(e, qid)
                if found in rejected:
                    found, problem = None, f"exact-match-rejected:{found}"

        pick = rc.decide(k, current, found, r)
        if pick:
            final[k] = pick
            how[k] = ("confirmed" if r.get("confirmed") else "kept" if pick == current else "exact-qid")
            if how[k] != "exact-qid":
                rec = get_entity(pick)
                if rec is None:
                    warnings.append(f"{k}: accepted {pick} is not in the local index (kept)")
                else:
                    mismatch = record_mismatch(e, rec)
                    if mismatch:
                        warnings.append(f"{k}: accepted {pick} looks like {mismatch} — check, then confirm or reject")
            print(f"  {k}: {pick} [{how[k]}]", file=sys.stderr)
            continue

        if r.get("none"):
            print(f"  {k}: none (review)", file=sys.stderr)
            continue

        cands = name_candidates(e, schema, rejected)
        if cands:
            flags = []
            if len(cands) > 1 and cands[1]["score"] >= cands[0]["score"] - TIE_MARGIN:
                flags.append("tie")
            if rc.years_conflict(e.get("birth_date"), cands[0]["birthDate"]):
                flags.append("birth-year-mismatch")
            if problem:
                flags.append(problem)
            queue[k] = {"name": e["name"], "wikidata": qid, "flags": flags, "candidates": cands}
            print(f"  {k}: REVIEW {cands[0]['id']} ({cands[0]['caption']}, {cands[0]['score']}) {flags}",
                  file=sys.stderr)
        else:
            print(f"  {k}: no match{f' ({problem})' if problem else ''}", file=sys.stderr)

    header = [
        "External identifiers — OpenSanctions IDs for entity reconciliation.",
        "Generated by scripts/opensanctions_reconcile.py; do not edit by hand.",
        "Review decisions live in reconcile_review.cue and are copied here as comments.",
        "",
        f"{len(final)} entities matched; {len(queue)} candidates awaiting review "
        "(scripts/opensanctions_results.json)",
    ]
    text = rc.render_overlay(SOURCE, header, final, reviews, entities.keys())
    try:
        overlay = rc.write_outputs(CUE_OVERLAY, text, old=old, new=final, reviews=reviews,
                                   out_dir=args.out_dir)
    except rc.ReviewGuardError as err:
        print(f"\nERROR: {err}", file=sys.stderr)
        return 2

    results = {
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "accepted": {k: {"id": final[k], "how": how[k]} for k in sorted(final)},
        "review_queue": queue,
        "warnings": warnings,
    }
    results_path = (args.out_dir / RESULTS_FILE.name) if args.out_dir else RESULTS_FILE
    results_path.write_text(json.dumps(results, indent=2, ensure_ascii=False) + "\n")

    added = sorted(set(final) - set(old))
    dropped = sorted(set(old) - set(final))
    print(f"\nDone: {len(final)} accepted (+{len(added)} -{len(dropped)}), "
          f"{len(queue)} for review, {len(warnings)} warnings", file=sys.stderr)
    for k in added:
        print(f"  + {k}: {final[k]} [{how[k]}]", file=sys.stderr)
    for k in dropped:
        print(f"  - {k}: {old[k]}", file=sys.stderr)
    for w in warnings:
        print(f"  ! {w}", file=sys.stderr)
    print(f"\nOutput:\n  {overlay}\n  {results_path}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
