#!/usr/bin/env python3
"""IRS Form 990 filings as evidence for the graph's foundations (SRC-025, ticket 67).

For every Foundation entity with an IRS-confirmed EIN, reads its e-filed
990, 990-PF and 990-EZ returns from the IRS's own Form 990 Series Downloads
(index CSV + batch ZIPs, tax years 2018 on) and the EO Business Master File,
and writes one overlay, irs990_documents.cue (package creeps):

  documents   one #Document per return (doc_type financial_record), keyed
              IRS990-<EIN>-<YYYYMM>: form, EIN, tax period and filed totals
              (facts, ADR-010). Never mission or Schedule O text.
  entities    the filing foundation cites each return as financial_record
              evidence and gets external_ids.ein. A Schedule I / 990-PF grant
              to an existing organisation, or a Part VII officer who is an
              existing person, becomes a connection staged at confidence low
              citing the return (ADR-005, ADR-007).
  flows       one donation flow per grant to an existing organisation, citing
              the return.

Matching is exact name or alias only (_match); fuzzy hits are counted and
reported, never written. Grants to individuals are counted, never named.
People named in a return (officers, directors, trustees, key employees) are
not written here: scripts/candidate_sweep.py reads them from the cached XML
of registered returns and commits them as hashed candidates (ADR-011).

ProPublica (SRC-024) is a lead only: with its gitignored cache present, a
Foundation without a confirmed EIN is checked against the IRS index and EO
BMF under the lead's EIN, and the outcome printed. Nothing from ProPublica is
written.

It also writes scripts/irs990_summary.json (ticket 78), which build.sh
publishes as site/data/irs990_summary.json: per foundation and tax year, the
filed totals, grants to organisations that are graph entities, and the
registered document ID. Every key is in IRS990_* of
scripts/enrichment_allowlist.py, and no person is named.

Cache: $UNIFY_CACHE_DIR/irs990/ (scripts/_irs990.py). It also writes
irs990/filings.json (document ID -> object ID) for candidate_sweep.py.

Usage:
  python3 -I scripts/irs990_sweep.py              # fetch what is missing, write
  python3 -I scripts/irs990_sweep.py --dry-run    # report only, write nothing tracked
  python3 -I scripts/irs990_sweep.py --offline    # cache only; if anything is
                                                  # missing, keep the existing overlay
"""
from __future__ import annotations

import argparse
import json
import pathlib
import shutil
import subprocess
import sys
from datetime import date

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _cache  # noqa: E402
import _irs990  # noqa: E402
import _match  # noqa: E402
import candidate_sweep as cs  # noqa: E402
import enrichment_allowlist as allow  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parent.parent
OVERLAY = "irs990_documents.cue"
SUMMARY = "scripts/irs990_summary.json"
SUMMARY_ATTRIBUTION = ("IRS Form 990 Series Downloads "
                       "(https://www.irs.gov/charities-non-profits/form-990-series-downloads): "
                       "public-disclosure records (IRC 6104), facts only")
SCRIPT = "scripts/irs990_sweep.py"
SOURCE = "IRS Form 990 Series Downloads (e-file XML)"

# EINs confirmed against the IRS's own records: the IRS index lists returns
# under this EIN whose filer name contains the entity's name (checked by
# confirm_ein on every run). Add one only after that check passes.
IRS_EINS = {
    "clinton_foundation": "311580204",
    "gratitude_america": "660789697",
    "terramar": "455091884",
}
# Name tokens the IRS filer name must contain, where the entity's display
# name differs from the legal name.
FILER_TOKENS = {"terramar": {"terramar", "project"}}


# ── inputs ───────────────────────────────────────────────────────

def cue_cmd():
    return ["mise", "exec", "--", "cue"] if shutil.which("mise") else ["cue"]


def load_entities(repo=REPO, skip=OVERLAY):
    """Entities from every root .cue except this sweep's own overlay, so its
    previous output never counts as 'already present'."""
    files = sorted(p.name for p in repo.glob("*.cue") if p.name != skip)
    out = subprocess.run(cue_cmd() + ["export", "-e", "entities"] + files, cwd=repo,
                         check=True, capture_output=True, text=True)
    return json.loads(out.stdout)


def foundations(entities):
    return sorted(k for k, e in entities.items() if (e.get("@type") or {}).get("Foundation"))


def confirm_ein(entity, rows):
    """True when an IRS index row's filer name contains every token of the
    entity's name (or FILER_TOKENS)."""
    want = FILER_TOKENS.get(entity["id"]) or set(_match.normalize(entity["name"]).split())
    return any(want <= set(_match.normalize(r.get("TAXPAYER_NAME", "")).split()) for r in rows)


def propublica_leads():
    """{entity id: EIN} from the gitignored ProPublica cache (SRC-024, lead)."""
    p = _cache.cache_dir("propublica") / "propublica_enriched.json"
    if not p.exists():
        return {}
    data = json.loads(p.read_text())
    return {k: str(v.get("ein")).zfill(9) for k, v in data.items() if v.get("ein")}


# ── model ────────────────────────────────────────────────────────

def doc_id(ein, period_end, form, taken):
    base = f"IRS990-{ein}-{period_end[:4]}{period_end[5:7]}"
    if base not in taken:
        return base
    return f"{base}-{form.replace('-', '')}"


def money(n):
    return f"${n:,}"


def describe(p):
    figs = [(k, p["totals"].get(k)) for k in ("revenue", "expenses", "assets_eoy", "grants_paid")]
    label = {"revenue": "total revenue", "expenses": "total expenses",
             "assets_eoy": "total assets at end of year", "grants_paid": "grants paid"}
    parts = [f"{label[k]} {money(v)}" for k, v in figs if v is not None]
    s = f"IRS Form {p['form']} return, EIN {p['ein']}, tax period {p['period_begin']} to {p['period_end']}"
    return s + (": " + "; ".join(parts) if parts else "")


def matcher(entities, kind):
    ents = [{"id": k, **e} for k, e in entities.items()
            if (e.get("@type") or {}).get(kind)]
    return _match.Matcher(ents, _match.entity_names, ident=lambda e: e["id"])


def exact(m, name, person=False):
    """Entity id for an exact or alias match, else (None, 'fuzzy'|'tie'|None).
    A person's name is tidied and tried with and without middle initials,
    as candidate_sweep's dedup does, so a 990 name that dedup drops as an
    existing entity is connected here instead (never neither)."""
    names = cs.variants([cs.display_name(cs.clean(name))]) if person else [name]
    hit, competing = m.match_one(names or [name])
    if hit and hit.method in ("exact", "alias"):
        return hit.record["id"], None
    if hit:
        return None, "fuzzy"
    return None, "tie" if competing else None


def build(entities, filings, today):
    """filings: [(entity id, index row, parsed return, zip url)].
    Returns {documents, entities, flows, manifest, summary, stats}."""
    orgs, people = matcher(entities, "Organization"), matcher(entities, "Person")
    docs, ents, flows, manifest, summary = {}, {}, {}, {}, {}
    stats = {"returns": 0, "grants_org": 0, "grants_org_matched": 0, "grants_individual": 0,
             "grants_fuzzy_or_tie": 0, "people": 0, "people_matched": 0,
             "people_fuzzy_or_tie": 0, "final_returns": 0}
    for eid, row, p, url in sorted(filings, key=lambda f: (f[0], f[2]["period_end"], f[2]["form"])):
        did = doc_id(p["ein"], p["period_end"], p["form"], docs)
        stats["returns"] += 1
        stats["final_returns"] += int(p["final_return"])
        mentions = {eid}
        year = int(p["period_end"][:4])
        member = _irs990.member_name(row["OBJECT_ID"])
        e = ents.setdefault(eid, {"evidence": {}, "external_ids": {"ein": p["ein"]},
                                  "connections": {}, "connection_details": {}})
        e["evidence"][did] = "financial_record"

        by_recipient = {}
        for g in p["grants"]:
            if g["kind"] == "person":
                stats["grants_individual"] += 1
                continue
            stats["grants_org"] += 1
            rid, why = exact(orgs, g["recipient"])
            if rid is None or rid == eid:
                stats["grants_fuzzy_or_tie"] += int(why is not None)
                continue
            stats["grants_org_matched"] += 1
            by_recipient[rid] = by_recipient.get(rid, 0) + (g["amount"] or 0)
        for rid, amt in sorted(by_recipient.items()):
            mentions.add(rid)
            flows[f"irs990_{eid}_to_{rid}_{year}"] = {
                "source": eid, "destination": rid, "amount": money(amt),
                "flow_type": "donation", "period": str(year),
                "evidence": {did: "financial_record"},
                "notes": f"Grants reported on IRS Form {p['form']} "
                         f"({'Schedule I' if p['form'] == '990' else 'grants paid'}), "
                         f"tax period ending {p['period_end']}.",
            }
            _connect(e, entities, eid, rid, did, "financial",
                     f"Grant recipient on IRS Form {p['form']} returns")

        for person in p["people"]:
            stats["people"] += 1
            pid, why = exact(people, person["name"], person=True)
            if pid is None:
                stats["people_fuzzy_or_tie"] += int(why is not None)
                continue
            stats["people_matched"] += 1
            mentions.add(pid)
            _connect(e, entities, eid, pid, did, "professional",
                     "Listed as an officer, director, trustee or key employee on IRS Form 990-series returns")

        docs[did] = {
            "description": describe(p),
            "doc_type": "financial_record",
            "source": SOURCE,
            "date": p["period_end"],
            "year": year,
            "url": url,
            "notes": f"IRS object ID {row['OBJECT_ID']}, file {member} in the batch ZIP at url.",
            "mentions": sorted(mentions),
        }
        manifest[did] = {"object_id": row["OBJECT_ID"], "ein": p["ein"],
                         "tax_period": row["TAX_PERIOD"], "form": p["form"], "entity": eid}
        summary.setdefault(eid, {"ein": p["ein"], "filings": []})["filings"].append(
            summary_filing(did, p, by_recipient))
    for e in ents.values():
        for k in ("connections", "connection_details"):
            if not e[k]:
                del e[k]
    return {"documents": docs, "entities": ents, "flows": flows, "manifest": manifest,
            "summary": summary, "stats": stats}


def _only(rec, keys):
    """rec restricted to the allowlisted keys, in allowlist order."""
    return {k: rec[k] for k in keys if k in rec}


def summary_filing(did, p, by_recipient):
    """One allowlisted filing record: totals and grants to graph entities."""
    t = p["totals"]
    rec = {"document_id": did, "form": p["form"], "tax_year": int(p["period_end"][:4]),
           "tax_period_end": p["period_end"],
           "revenue": t.get("revenue"), "expenses": t.get("expenses"),
           "assets_eoy": t.get("assets_eoy"), "grants_paid": t.get("grants_paid"),
           "grants": [_only({"recipient": rid, "amount": amt}, allow.IRS990_GRANT)
                      for rid, amt in sorted(by_recipient.items())]}
    return _only(rec, allow.IRS990_FILING)


def render_summary(model):
    """scripts/irs990_summary.json text: no retrieval date, so a re-run is a no-op."""
    data = {"source": "SRC-025", "attribution": SUMMARY_ATTRIBUTION,
            "foundations": {eid: _only(f, allow.IRS990_FOUNDATION)
                            for eid, f in sorted(model["summary"].items())}}
    return json.dumps(_only(data, allow.IRS990_SUMMARY), indent=1, ensure_ascii=False) + "\n"


def _connect(e, entities, eid, other, did, rel, note):
    """Stage eid -> other at confidence low citing did, or only add the
    citation when another file already has details for the pair."""
    e["connections"][other] = True
    existing = ((entities.get(eid) or {}).get("connection_details") or {}).get(other)
    d = e["connection_details"].setdefault(
        other, {"evidence": {}} if existing else
        {"confidence": "low", "rel_type": rel, "evidence": {}, "notes": note})
    d["evidence"][did] = "financial_record"


# ── output ───────────────────────────────────────────────────────

def q(s):
    return json.dumps(s, ensure_ascii=False)


def lbl(k):
    return k if k.replace("_", "").isalnum() and not k[0].isdigit() else q(k)


def render(model, gaps, today):
    out = [f"// GENERATED by {SCRIPT}; do not edit by hand.",
           "// Source: SRC-025 IRS Form 990 Series Downloads (https://www.irs.gov/charities-non-profits/form-990-series-downloads)",
           "// and the EO Business Master File extract. Public-disclosure records (IRC 6104); facts only (ADR-010).",
           f"// Retrieved {today}. Foundations checked and gaps:"]
    out += [f"//   {g}" for g in gaps]
    out += ["package creeps", "", "documents: {"]
    for did, d in sorted(model["documents"].items()):
        out.append(f"\t{q(did)}: {{")
        for k in ("description", "doc_type", "source", "date", "year", "url", "notes"):
            out.append(f"\t\t{k}: {d[k] if k == 'year' else q(d[k])}")
        out.append("\t\tmentions: {" + ", ".join(f"{lbl(m)}: true" for m in d["mentions"]) + "}")
        out.append("\t}")
    out += ["}", "", "entities: {"]
    for eid, e in sorted(model["entities"].items()):
        out.append(f"\t{lbl(eid)}: {{")
        out.append("\t\tevidence: {" + ", ".join(f"{q(k)}: {q(v)}" for k, v in sorted(e["evidence"].items())) + "}")
        out.append(f"\t\texternal_ids: ein: {q(e['external_ids']['ein'])}")
        if e.get("connections"):
            out.append("\t\tconnections: {" + ", ".join(f"{lbl(k)}: true" for k in sorted(e["connections"])) + "}")
        if e.get("connection_details"):
            out.append("\t\tconnection_details: {")
            for o, d in sorted(e["connection_details"].items()):
                fields = [f"{k}: {q(d[k])}" for k in ("confidence", "rel_type") if k in d]
                fields.append("evidence: {" + ", ".join(f"{q(k)}: {q(v)}" for k, v in sorted(d["evidence"].items())) + "}")
                if "notes" in d:
                    fields.append(f"notes: {q(d['notes'])}")
                out.append(f"\t\t\t{lbl(o)}: {{{', '.join(fields)}}}")
            out.append("\t\t}")
        out.append("\t}")
    out += ["}", "", "flows: {"]
    for fid, f in sorted(model["flows"].items()):
        out.append(f"\t{lbl(fid)}: {{")
        for k in ("source", "destination", "amount", "flow_type", "period"):
            out.append(f"\t\t{k}: {q(f[k])}")
        out.append("\t\tevidence: {" + ", ".join(f"{q(k)}: {q(v)}" for k, v in sorted(f["evidence"].items())) + "}")
        out.append(f"\t\tnotes: {q(f['notes'])}")
        out.append("\t}")
    out += ["}", ""]
    return "\n".join(out)


# ── main ─────────────────────────────────────────────────────────

def collect(entities, root, offline, years, opener=None):
    """Read every target's returns. Returns (filings, gaps, missing)."""
    kw = {"opener": opener} if opener else {}
    targets = foundations(entities)
    confirmed = {k: v for k, v in IRS_EINS.items() if k in targets}
    leads = {k: v for k, v in propublica_leads().items() if k in targets and k not in confirmed}
    eins = set(confirmed.values()) | set(leads.values())
    rows = list(_irs990.index_rows(root, years, eins, offline, **kw))
    bmf = _irs990.eo_bmf(root, eins, offline, **kw)
    urls = _irs990.zip_urls(root, offline, **kw)
    filings, gaps, missing = [], [], []
    yr = f"{min(years)}-{max(years)}"
    for eid in targets:
        ein = confirmed.get(eid)
        if ein is None:
            lead = leads.get(eid)
            if lead:
                n = sum(1 for r in rows if r["EIN"].zfill(9) == lead)
                gaps.append(f"{eid}: no IRS-confirmed EIN. The internal lead's EIN has {n} return{'' if n == 1 else 's'} "
                            f"in the IRS index {yr} and is {'on' if lead in bmf else 'not on'} the EO BMF; not published")
            else:
                gaps.append(f"{eid}: no IRS-confirmed EIN; no return found in the IRS index {yr}")
            continue
        mine = [r for r in rows if r["EIN"].zfill(9) == ein]
        if not confirm_ein({"id": eid, **entities[eid]}, mine):
            gaps.append(f"{eid}: IRS filer name does not match the entity; nothing registered")
            continue
        status = "on the EO BMF" if ein in bmf else "not on the current EO BMF (terminated, revoked or merged)"
        latest = _irs990.latest_returns(mine)
        got, absent = 0, []
        for r in latest:
            try:
                data, url = _irs990.xml_for(root, r, urls, offline, **kw)
            except _irs990.Offline:
                missing.append(r["OBJECT_ID"])
                continue
            if data is None:
                absent.append(r["TAX_PERIOD"])
                continue
            filings.append((eid, r, _irs990.parse(data), url))
            got += 1
        line = f"{eid}: EIN {ein}, {status}; {got} e-filed return{'' if got == 1 else 's'} read (index {yr})"
        if absent:
            line += f"; indexed but in no batch ZIP: tax periods {', '.join(sorted(absent))}"
        gaps.append(line)
    return filings, gaps, missing


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", help="report only; write no tracked file")
    ap.add_argument("--offline", action="store_true",
                    help="cache only; when a file is missing, keep the existing overlay")
    ap.add_argument("--date", default=date.today().isoformat())
    a = ap.parse_args(argv)
    root = _irs990.cache_root()
    years = range(_irs990.FIRST_INDEX_YEAR, int(a.date[:4]) + 1)
    entities = load_entities()
    try:
        filings, gaps, missing = collect(entities, root, a.offline, years)
    except _irs990.Offline as e:
        missing, filings, gaps = [str(e)], [], []
    out = REPO / OVERLAY
    if missing:
        print(f"offline: {len(missing)} files not cached; "
              f"{'kept the existing ' + OVERLAY + ' and ' + SUMMARY if out.exists() else 'nothing written'}")
        return 0
    model = build(entities, filings, a.date)
    for g in gaps:
        print("  " + g)
    print("counts: " + ", ".join(f"{k} {v}" for k, v in model["stats"].items()))
    print(f"documents {len(model['documents'])}, flows {len(model['flows'])}, "
          f"entities touched {len(model['entities'])}")
    if a.dry_run:
        print("dry run: nothing written")
        return 0
    text = render(model, gaps, a.date)
    if out.exists() and _body(out.read_text()) == _body(text):
        print(f"{OVERLAY}: unchanged")
    else:
        out.write_text(text)
        print(f"wrote {OVERLAY}")
    summ, stext = REPO / SUMMARY, render_summary(model)
    if summ.exists() and summ.read_text() == stext:
        print(f"{SUMMARY}: unchanged")
    else:
        summ.write_text(stext)
        print(f"wrote {SUMMARY}")
    _irs990.private_write(root / "filings.json",
                          json.dumps(model["manifest"], indent=1, sort_keys=True).encode())
    return 0


def _body(text):
    """The overlay without its Retrieved date, so a re-run is a no-op."""
    return "\n".join(ln for ln in text.splitlines() if not ln.startswith("// Retrieved"))


if __name__ == "__main__":
    sys.exit(main())
