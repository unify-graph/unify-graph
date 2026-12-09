#!/usr/bin/env python3
"""Bulk DugganUSA API sweep for low-mention entities.

Queries the DugganUSA Epstein Files API for entities with few or no mentions,
recording hit counts and top result snippets for evidence reconciliation.

Usage:
  python3 scripts/duggan_sweep.py [--threshold N]
  python3 scripts/duggan_sweep.py --offline

Both modes also write documents_generated.cue: one #Document stub per EFTA
ID cited in duggan_evidence.cue (ADR-005). --offline skips the API sweep and
builds the stubs from duggan_evidence.cue alone, with a generic description.
Needs `cue` on PATH (run via `mise exec --`).

API: https://analytics.dugganusa.com/api/v1/search
No authentication required.
"""
import json
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
import urllib.parse
from datetime import datetime, timezone
from pathlib import Path

API_URL = "https://analytics.dugganusa.com/api/v1/search"
UA = "unify-graph/1.0 (Epstein network research; contact@dugganusa.com)"
RATE_LIMIT = 1.0  # seconds between requests

# Entities with mention_count <= this are swept
DEFAULT_THRESHOLD = 20

# ── Document stub emission (ADR-005) ──────────────────────────────
EVIDENCE_FILE = Path("duggan_evidence.cue")
HAND_DOCUMENTS_FILE = Path("documents.cue")
GENERATED_DOCUMENTS_FILE = Path("documents_generated.cue")
DOC_SOURCE = "DOJ EFTA via DugganUSA"
GENERIC_DESCRIPTION = "EFTA document cited by DugganUSA"
# #EvidenceStrength values that are also #Document.doc_type values
STRENGTH_DOC_TYPES = {
    "email", "flight_log", "court_filing", "financial_record",
    "photograph", "text_message",
}
DESCRIPTION_MAX = 200
_IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def api_search(query, max_results=10):
    """Search DugganUSA API, return parsed response or None."""
    params = urllib.parse.urlencode({
        "q": query,
        "indexes": "epstein_files",
        "limit": str(max_results),
    })
    url = f"{API_URL}?{params}"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=15) as resp:
            return json.loads(resp.read())
    except urllib.error.HTTPError as e:
        print(f"  HTTP {e.code}: {e.reason}", file=sys.stderr)
        return None
    except Exception as e:
        print(f"  ERROR: {e}", file=sys.stderr)
        return None


def extract_hits(response):
    """Extract hit count and top results from API response.

    DugganUSA response shape:
      {success: bool, data: {query, totalHits: int, hits: [{content_preview, source, dataset, efta_id, ...}]}}
    """
    if not response or not isinstance(response, dict):
        return 0, []

    data = response.get("data", {})
    if not isinstance(data, dict):
        return 0, []

    total = data.get("totalHits", 0)
    raw_hits = data.get("hits", [])

    hits = []
    for r in raw_hits[:10]:
        hits.append({
            "efta_id": r.get("efta_id", ""),
            "snippet": (r.get("content_preview", "") or r.get("content", ""))[:300],
            "source": r.get("source", ""),
            "dataset": r.get("dataset", ""),
            "doc_type": r.get("doc_type", ""),
            "people": r.get("people", []),
            "file_path": r.get("file_path", ""),
        })

    return total, hits


def cue_export_file(path, expr):
    """Export one expression from a single CUE file (not the whole package)."""
    out = subprocess.run(
        ["cue", "export", str(path), "-e", expr],
        check=True, capture_output=True, text=True,
    )
    return json.loads(out.stdout)


def _cue_key(key):
    return key if _IDENT.match(key) else json.dumps(key)


def _description_from_hits(sweep_results):
    """Map EFTA ID -> short description from DugganUSA hit snippets."""
    descs = {}
    if not sweep_results:
        return descs
    for key in sorted(sweep_results):
        for hit in sweep_results[key].get("top_results", []):
            efta = hit.get("efta_id") or ""
            snippet = " ".join((hit.get("snippet") or "").split())
            if efta and snippet and efta not in descs:
                if len(snippet) > DESCRIPTION_MAX:
                    snippet = snippet[:DESCRIPTION_MAX].rstrip() + "..."
                descs[efta] = snippet
    return descs


def build_document_stubs(sweep_results=None):
    """Return {doc_id: stub} for every EFTA ID cited in duggan_evidence.cue.

    IDs already registered by hand in documents.cue get only `mentions`,
    so the stub cannot conflict with the authoritative hand entry.
    """
    evidence = cue_export_file(EVIDENCE_FILE, "entities")
    hand_ids = set(cue_export_file(HAND_DOCUMENTS_FILE, "documents"))
    descs = _description_from_hits(sweep_results)

    cited = {}  # doc_id -> {"mentions": set, "strengths": set}
    for ent, body in evidence.items():
        for doc_id, strength in body.get("evidence", {}).items():
            rec = cited.setdefault(doc_id, {"mentions": set(), "strengths": set()})
            rec["mentions"].add(ent)
            if isinstance(strength, str):
                rec["strengths"].add(strength)

    stubs = {}
    for doc_id, rec in cited.items():
        stub = {"mentions": sorted(rec["mentions"])}
        if doc_id not in hand_ids:
            types = rec["strengths"] & STRENGTH_DOC_TYPES
            # One unambiguous doc-type strength wins; none or conflicting -> efta_release
            doc_type = next(iter(types)) if len(types) == 1 else "efta_release"
            stub = {
                "description": descs.get(doc_id, GENERIC_DESCRIPTION),
                "doc_type": doc_type,
                "source": DOC_SOURCE,
                **stub,
            }
        stubs[doc_id] = stub
    return stubs, hand_ids


def render_documents_cue(stubs, hand_ids):
    """Render stubs as deterministic CUE (sorted keys, no timestamp)."""
    n_hand = sum(1 for d in stubs if d in hand_ids)
    lines = [
        "// DugganUSA #Document stubs (ADR-005). GENERATED; do not edit.",
        "// Regenerate: mise exec -- python3 scripts/duggan_sweep.py --offline",
        "// Source: EFTA IDs cited in duggan_evidence.cue. documents.cue stays",
        "// authoritative: IDs registered there get only `mentions` here.",
        f"// Stubs: {len(stubs)} ({len(stubs) - n_hand} new, {n_hand} hand-registered)",
        "package creeps",
        "",
        "documents: {",
    ]
    for doc_id in sorted(stubs):
        stub = stubs[doc_id]
        fields = []
        for f in ("description", "doc_type", "source"):
            if f in stub:
                fields.append(f"{f}: {json.dumps(stub[f], ensure_ascii=False)}")
        mentions = ", ".join(f"{_cue_key(m)}: true" for m in stub["mentions"])
        fields.append(f"mentions: {{{mentions}}}")
        lines.append(f"\t{json.dumps(doc_id)}: {{{', '.join(fields)}}}")
    lines.append("}")
    return "\n".join(lines) + "\n"


def write_documents_generated(sweep_results=None):
    stubs, hand_ids = build_document_stubs(sweep_results)
    GENERATED_DOCUMENTS_FILE.write_text(render_documents_cue(stubs, hand_ids))
    print(f"Document stubs: {len(stubs)} -> {GENERATED_DOCUMENTS_FILE}")


def main():
    if "--offline" in sys.argv:
        write_documents_generated()
        return

    threshold = DEFAULT_THRESHOLD
    if "--threshold" in sys.argv:
        idx = sys.argv.index("--threshold")
        if idx + 1 < len(sys.argv):
            threshold = int(sys.argv[idx + 1])

    # Load entities (name + aliases) live from CUE via the shared matcher
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import _match
    entities = _match.load_entities()

    # Filter to low-mention entities
    targets = {}
    for key, ent in entities.items():
        mentions = ent.get("mention_count", 0)
        if mentions <= threshold:
            targets[key] = ent

    print(f"DugganUSA sweep: {len(targets)} entities with mention_count <= {threshold}\n")

    results = {}
    errors = []
    new_hits = 0

    for key in sorted(targets.keys()):
        ent = targets[key]
        name = ent["name"]
        old_mentions = ent.get("mention_count", 0)

        sys.stdout.write(f"  {key:<30} {name:<30} (was {old_mentions}) ... ")
        sys.stdout.flush()

        resp = None
        for q in _match.entity_names(ent):  # name, then each alias
            r = api_search(q)
            time.sleep(RATE_LIMIT)
            if r is not None and (resp is None or extract_hits(r)[0] > extract_hits(resp)[0]):
                resp = r  # keep the query with the most hits

        if resp is None:
            errors.append(key)
            print("ERROR")
            continue

        total, hits = extract_hits(resp)

        results[key] = {
            "name": name,
            "old_mentions": old_mentions,
            "new_total": total,
            "delta": total - old_mentions if total > old_mentions else 0,
            "top_results": hits[:5],
            "raw_response_keys": list(resp.keys()) if isinstance(resp, dict) else type(resp).__name__,
        }

        marker = " NEW!" if total > old_mentions else ""
        if total > 0:
            new_hits += 1
        print(f"{total} hits{marker}")

    # Write results
    output = {
        "timestamp": datetime.now(tz=timezone.utc).isoformat(),
        "threshold": threshold,
        "entities_swept": len(targets),
        "entities_with_hits": new_hits,
        "errors": errors,
        "results": results,
    }

    out_path = Path("scripts/duggan_sweep_results.json")
    with open(out_path, "w") as f:
        json.dump(output, f, indent=2)

    print(f"\nDone: {len(targets)} swept, {new_hits} with hits, {len(errors)} errors")
    print(f"Output: {out_path}")

    write_documents_generated(results)

    # Summary of entities with significant new hits
    upgrades = [(k, v) for k, v in results.items() if v["new_total"] > v["old_mentions"]]
    if upgrades:
        upgrades.sort(key=lambda x: x[1]["new_total"], reverse=True)
        print(f"\nEntities with new/increased hits ({len(upgrades)}):")
        for key, data in upgrades[:20]:
            print(f"  {key:<30} {data['old_mentions']:>5} -> {data['new_total']:>5}  (+{data['delta']})")
            for hit in data["top_results"][:2]:
                title = hit.get("title", "")[:60]
                if title:
                    print(f"    > {title}")


if __name__ == "__main__":
    main()
