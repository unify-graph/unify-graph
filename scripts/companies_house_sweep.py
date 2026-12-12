#!/usr/bin/env python3
"""UK Companies House company numbers for the graph's organisations (SRC-028, ticket 89).

Reads the Companies House Free Company Data Product (one bulk CSV in a ZIP,
no API key; live companies only) and writes two CUE overlays (package creeps):

  companies_house_ids.cue        external_ids.uk_company on Organization entities
  companies_house_documents.cue  one #Document (doc_type "registry_record",
                                 ID UKCH-<company number>) per matched company,
                                 cited as "documentary" evidence on the entity

and a review list, docs/sources/companies-house-review.tsv.

Matching (conservative; a register of about 5.8M companies has namesakes for
most short names):
  - Scope: every Organization entity (not Property or Aircraft). An entity is
    "UK-linked" when Wikidata gives it a Companies House ID (P2622), country
    United Kingdom (P17), its nationality is United Kingdom, or its role says UK.
  - A company is accepted only when Wikidata P2622 on the entity's QID lists
    its number, the number is in the bulk file, the company's current name
    equals the entity's name or an alias after normalisation (_match.normalize,
    then legal-form words such as PLC, LIMITED, LTD, LLP stripped from the end;
    for a P2622-confirmed number one trailing HOLDINGS or GROUP is also stripped),
    exactly one company passes, and the dates do not contradict the graph (an
    incorporation year before the entity's founding year is a contradiction;
    a later one is not, since old firms were re-incorporated).
  - Everything else with a candidate goes to the review list: a P2622 number
    whose name differs or that is not in the live file, and exact-name matches
    (current or previous names) that Wikidata does not confirm.

Published per company: name, number, category, status, incorporation and
dissolution dates, SIC codes, previous names. Registered office addresses are
never written (they are read from the CSV only to be dropped). Officer
appointments need the REST API and a key; none is used, so officers are
deferred.

The ZIP is untrusted data: it is streamed from the shared cache
(companies-house/) and only parsed as CSV, never extracted. The rows that
match an entity name or a P2622 number are cached as filtered-<snapshot>.json
so `--offline` re-runs in seconds. Run with `python3 -I`.

Usage:
  python3 -I scripts/companies_house_sweep.py [--offline] [--dry-run]
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import io
import json
import re
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # -I drops the script dir
import _cache  # noqa: E402
import _docs  # noqa: E402
import _match  # noqa: E402
import enrichment_allowlist as allowlist  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
CACHE = _cache.cache_dir("companies-house")
BASE = "https://download.companieshouse.gov.uk/"
INDEX = BASE + "en_output.html"
SPARQL = "https://query.wikidata.org/sparql"
UA = "unify-graph-sweep/1.0"
SOURCE = "Companies House Free Company Data Product"
REGISTER_URL = "https://find-and-update.company-information.service.gov.uk/company/"
IDS_OUT = "companies_house_ids.cue"
DOCS_OUT = "companies_house_documents.cue"
REVIEW_OUT = "docs/sources/companies-house-review.tsv"
UK_QID = "Q145"

# Legal-form words stripped from the end of a normalised name (both sides).
LEGAL_FORMS = [
    "public limited company", "limited liability partnership", "limited partnership",
    "community interest company", "cyfyngedig", "limited", "ltd", "plc", "llp", "lp",
    "cyf", "ccc", "cic", "unlimited",
]

# CSV columns read. RegAddress.* is deliberately absent: never read into a row.
KEEP = ["CompanyName", "CompanyNumber", "CompanyCategory", "CompanyStatus",
        "CountryOfOrigin", "DissolutionDate", "IncorporationDate",
        "SICCode.SicText_1", "SICCode.SicText_2", "SICCode.SicText_3", "SICCode.SicText_4"]
PREV = [(f"PreviousName_{i}.CONDATE", f"PreviousName_{i}.CompanyName") for i in range(1, 11)]


# ── names ─────────────────────────────────────────────────────────

def key(name: str) -> str:
    """Normalised name without a trailing legal form or a leading "the"."""
    toks = _match.normalize(name).split()
    if toks[:1] == ["the"] and len(toks) > 1:
        toks = toks[1:]
    changed = True
    while changed and toks:
        changed = False
        s = " ".join(toks)
        for form in LEGAL_FORMS:
            if s.endswith(" " + form):
                toks = s[: -len(form) - 1].split()
                changed = True
                break
    return " ".join(toks)


def iso(d: str) -> str:
    """DD/MM/YYYY -> YYYY-MM-DD ('' stays '')."""
    d = (d or "").strip()
    if not d:
        return ""
    return datetime.strptime(d, "%d/%m/%Y").strftime("%Y-%m-%d")


# ── fetching ──────────────────────────────────────────────────────

def _get(url: str, **kw):
    req = urllib.request.Request(url, headers={"User-Agent": UA}, **kw)
    return urllib.request.urlopen(req, timeout=120)


def snapshot_zip(offline: bool) -> Path:
    """The newest BasicCompanyDataAsOneFile ZIP, downloaded into the cache if missing."""
    CACHE.mkdir(parents=True, exist_ok=True)
    if offline:
        zips = sorted(CACHE.glob("BasicCompanyDataAsOneFile-*.zip"))
        if not zips:
            sys.exit("companies-house: --offline but no snapshot ZIP in the cache")
        return zips[-1]
    html = _get(INDEX).read().decode("utf-8", "replace")
    names = sorted(set(re.findall(r'href="(BasicCompanyDataAsOneFile-\d{4}-\d{2}-\d{2}\.zip)"', html)))
    if not names:
        sys.exit("companies-house: no BasicCompanyDataAsOneFile link on the download page")
    path = CACHE / names[-1]
    with _get(BASE + names[-1], method="HEAD") as r:
        size = int(r.headers.get("Content-Length") or 0)
        modified = r.headers.get("Last-Modified", "")
    if not path.exists() or path.stat().st_size != size:
        part = path.with_suffix(".zip.part")
        print(f"companies-house: downloading {names[-1]} ({size / 1e6:.0f} MB)", file=sys.stderr)
        with _get(BASE + names[-1]) as r, open(part, "wb") as f:
            while chunk := r.read(1 << 20):
                f.write(chunk)
        part.replace(path)
    meta_path = CACHE / "meta.json"
    meta = json.loads(meta_path.read_text()) if meta_path.exists() else {}
    if meta.get(path.name, {}).get("size") != path.stat().st_size:
        h = hashlib.sha256()
        with open(path, "rb") as f:
            while chunk := f.read(1 << 20):
                h.update(chunk)
        meta[path.name] = {"size": path.stat().st_size, "sha256": h.hexdigest(),
                           "last_modified": modified,
                           "retrieved": datetime.now(timezone.utc).strftime("%Y-%m-%d")}
        meta_path.write_text(json.dumps(meta, indent=1, sort_keys=True))
    return path


def wikidata(qids: list[str], offline: bool) -> dict:
    """{qid: {"p2622": [numbers], "uk": bool}} from Wikidata, cached."""
    cache = CACHE / "wikidata.json"
    have = json.loads(cache.read_text()) if cache.exists() else {}
    missing = [q for q in qids if q not in have]
    if missing and not offline:
        q = ("SELECT ?item ?ch ?country WHERE { VALUES ?item { %s } "
             "OPTIONAL { ?item wdt:P2622 ?ch } OPTIONAL { ?item wdt:P17 ?country } }"
             % " ".join("wd:" + x for x in missing))
        url = SPARQL + "?" + urllib.parse.urlencode({"query": q, "format": "json"})
        with _get(url) as r:
            rows = json.load(r)["results"]["bindings"]
        for x in missing:
            have[x] = {"p2622": [], "uk": False}
        for b in rows:
            rec = have[b["item"]["value"].rsplit("/", 1)[-1]]
            ch = b.get("ch", {}).get("value")
            if ch and ch not in rec["p2622"]:
                rec["p2622"].append(ch)
            if b.get("country", {}).get("value", "").endswith("/" + UK_QID):
                rec["uk"] = True
        cache.write_text(json.dumps(have, indent=1, sort_keys=True))
    return {q: have.get(q, {"p2622": [], "uk": False}) for q in qids}


def filtered_rows(zpath: Path, keys: set, numbers: set) -> list[dict]:
    """Rows whose current or previous name key is in keys, or whose number is in
    numbers. Cached per snapshot and per query set."""
    tag = hashlib.sha256(json.dumps([sorted(keys), sorted(numbers)]).encode()).hexdigest()[:12]
    cache = CACHE / f"filtered-{zpath.stem}-{tag}.json"
    if cache.exists():
        return json.loads(cache.read_text())
    out = []
    with zipfile.ZipFile(zpath) as z:
        (member,) = [n for n in z.namelist() if n.endswith(".csv")]
        with z.open(member) as raw:
            reader = csv.reader(io.TextIOWrapper(raw, encoding="utf-8", errors="replace", newline=""))
            header = [h.strip() for h in next(reader)]
            ix = {h: i for i, h in enumerate(header)}
            for rec in reader:
                if len(rec) != len(header):
                    continue
                num = rec[ix["CompanyNumber"]].strip()
                names = [rec[ix["CompanyName"]]] + [rec[ix[n]] for _, n in PREV if rec[ix[n]].strip()]
                if num not in numbers and not any(key(n) in keys for n in names):
                    continue
                row = {k: rec[ix[k]].strip() for k in KEEP}
                row["previous"] = [[iso(rec[ix[d]]), rec[ix[n]].strip()] for d, n in PREV
                                   if rec[ix[n]].strip()]
                out.append(row)
    cache.write_text(json.dumps(out, indent=1))
    return out


# ── matching ──────────────────────────────────────────────────────

def is_org(ent: dict) -> bool:
    t = ent.get("@type") or {}
    return "Organization" in t and "Person" not in t


def uk_linked(ent: dict, wd: dict) -> bool:
    role = ent.get("role") or ""
    return bool(wd.get("p2622") or wd.get("uk") or ent.get("nationality") == "United Kingdom"
                or re.search(r"\bUK\b|United Kingdom|British", role))


# Group words stripped from the end of a company name only when Wikidata P2622
# already confirms the number (e.g. HSBC HOLDINGS PLC for the entity HSBC). Not
# used for name-only hits, which go to review regardless.
GROUP_WORDS = ("holdings", "group")


def confirmed_key(name: str) -> str:
    """key() with one trailing group word stripped (P2622-confirmed numbers only)."""
    k = key(name)
    for w in GROUP_WORDS:
        if k.endswith(" " + w):
            return k[: -len(w) - 1]
    return k


def dates_contradict(ent: dict, row: dict) -> bool:
    founded = (ent.get("founding_date") or "")[:4]
    inc = iso(row["IncorporationDate"])[:4]
    return bool(founded and inc and int(inc) < int(founded))


def match(entities: dict, wds: dict, rows: list[dict]):
    """(accepted {eid: row}, review [tsv rows], stats)."""
    by_num = {r["CompanyNumber"]: r for r in rows}
    by_key: dict[str, list[dict]] = {}
    for r in rows:
        for n in [r["CompanyName"]] + [p[1] for p in r["previous"]]:
            by_key.setdefault(key(n), []).append(r)
    accepted, review = {}, []
    stats = {"orgs": 0, "uk_linked": 0}
    for eid, ent in sorted(entities.items()):
        if not is_org(ent):
            continue
        stats["orgs"] += 1
        wd = wds.get((ent.get("external_ids") or {}).get("wikidata", ""), {})
        uk = uk_linked(ent, wd)
        stats["uk_linked"] += uk
        ekeys = {key(n) for n in _match.entity_names(ent)} - {""}
        ok, held = [], []
        for num in wd.get("p2622", []):
            r = by_num.get(num)
            if r is None:
                held.append((num, None, "Wikidata P2622 number not in the live-companies file "
                                        "(dissolved, or not a live company)"))
            elif key(r["CompanyName"]) not in ekeys and confirmed_key(r["CompanyName"]) not in ekeys:
                held.append((num, r, "Wikidata P2622 confirms the number; current name differs "
                                     "from the entity name"))
            elif dates_contradict(ent, r):
                held.append((num, r, "incorporated before the entity's founding year"))
            else:
                ok.append(r)
        if len(ok) == 1:
            accepted[eid] = ok[0]
        else:
            for r in ok:
                held.append((r["CompanyNumber"], r, "more than one P2622 company passes"))
        seen = {n for n, _, _ in held} | {r["CompanyNumber"] for r in ok}
        name_hits = {}
        for k in ekeys:
            for r in by_key.get(k, []):
                if r["CompanyNumber"] not in seen:
                    name_hits[r["CompanyNumber"]] = r
        for num, r in sorted(name_hits.items()):
            prev_only = key(r["CompanyName"]) not in ekeys
            held.append((num, r, ("previous name" if prev_only else "current name")
                         + " matches exactly; no Wikidata P2622 confirmation"))
        for num, r, why in held:
            review.append({"entity": eid, "uk_linked": "yes" if uk else "no",
                           "company_number": num,
                           "company_name": r["CompanyName"] if r else "",
                           "status": r["CompanyStatus"] if r else "",
                           "incorporated": iso(r["IncorporationDate"]) if r else "",
                           "reason": why})
    return accepted, review, stats


# ── output ────────────────────────────────────────────────────────

def doc_id(row: dict) -> str:
    return f"UKCH-{row['CompanyNumber']}"


def document(eid: str, row: dict, snapshot: str) -> dict:
    sics = [row[f"SICCode.SicText_{i}"] for i in range(1, 5) if row[f"SICCode.SicText_{i}"]
            and row[f"SICCode.SicText_{i}"] != "None Supplied"]
    inc, dis = iso(row["IncorporationDate"]), iso(row["DissolutionDate"])
    parts = [f"Companies House register: {row['CompanyName']} (company number {row['CompanyNumber']}), "
             f"{row['CompanyCategory']}, status {row['CompanyStatus']}"]
    if inc:
        parts.append(f"incorporated {inc}")
    if dis:
        parts.append(f"dissolved {dis}")
    text = ", ".join(parts)
    if sics:
        text += ". SIC: " + "; ".join(sics)
    if row["previous"]:
        text += ". Previous names: " + "; ".join(
            f"{n} (changed {d})" if d else n for d, n in row["previous"])
    text += f". Free Company Data Product snapshot {snapshot}"
    body = {"description": text, "doc_type": "registry_record", "source": SOURCE,
            "url": REGISTER_URL + row["CompanyNumber"], "mentions": {eid: True}}
    if inc:
        body["date"] = inc
        body["year"] = int(inc[:4])
    assert set(body) | {"doc_id"} <= set(allowlist.CH_DOCUMENT), body
    return body


def cue_str(s: str) -> str:
    return json.dumps(s, ensure_ascii=False)


def header(zname: str, meta: dict, what: str) -> str:
    m = meta.get(zname, {})
    return (f"// GENERATED by scripts/companies_house_sweep.py; do not edit by hand.\n"
            f"// Source: SRC-028 {SOURCE} ({INDEX})\n"
            f"// {zname} (sha256 {m.get('sha256', 'unknown')}); retrieved {m.get('retrieved', 'unknown')}.\n"
            f"// Contains public sector information licensed under the Open Government Licence v3.0.\n"
            f"// {what}\n"
            "package creeps\n\n")


def write(accepted, review, zname, snapshot, dry_run):
    meta_path = CACHE / "meta.json"
    meta = json.loads(meta_path.read_text()) if meta_path.exists() else {}
    foreign = _docs.owned_elsewhere(DOCS_OUT)
    ids = header(zname, meta, "Company numbers on Organization entities only: Wikidata P2622 and the "
                              "normalised name agree (legal form, and HOLDINGS or GROUP, stripped; ticket 89).")
    ids += "entities: {\n"
    for eid, r in sorted(accepted.items()):
        ids += (f"\t// {eid}: {r['CompanyName']}, {r['CompanyStatus']}, incorporated "
                f"{iso(r['IncorporationDate'])}\n")
        ids += f"\t{eid}: external_ids: uk_company: {cue_str(r['CompanyNumber'])}\n"
    ids += "}\n"
    docs = header(zname, meta, "One registry_record per matched company. Registered office "
                               "addresses and officers are never written.")
    docs += "documents: {\n"
    for eid, r in sorted(accepted.items()):
        did = doc_id(r)
        body = document(eid, r, snapshot)
        if did in foreign:
            body = _docs.stub_or_mentions(did, body, foreign)
        docs += f"\t{cue_str(did)}: {{\n"
        for k, v in body.items():
            if k == "mentions":
                inner = ", ".join(f"{m}: true" for m in sorted(v))
                docs += f"\t\tmentions: {{{inner}}}\n"
            elif isinstance(v, int):
                docs += f"\t\t{k}: {v}\n"
            else:
                docs += f"\t\t{k}: {cue_str(v)}\n"
        docs += "\t}\n"
    docs += "}\n\nentities: {\n"
    for eid, r in sorted(accepted.items()):
        docs += f"\t{eid}: evidence: {{{cue_str(doc_id(r))}: \"documentary\"}}\n"
    docs += "}\n"
    tsv = ["# GENERATED by scripts/companies_house_sweep.py. Companies House matches held back "
           "for human review (ticket 89).",
           "# Columns: entity id, UK-linked, company number, company name, status, incorporated, reason.",
           "# Company register data only; never registered office addresses or anything about officers.",
           "\t".join(["entity", "uk_linked", "company_number", "company_name", "status",
                      "incorporated", "reason"])]
    for x in review:
        tsv.append("\t".join(x[c].replace("\t", " ") for c in
                             ["entity", "uk_linked", "company_number", "company_name", "status",
                              "incorporated", "reason"]))
    if dry_run:
        print(ids + "\n" + docs)
        return
    (REPO / IDS_OUT).write_text(ids)
    (REPO / DOCS_OUT).write_text(docs)
    subprocess.run(_match._cue_cmd() + ["fmt", IDS_OUT, DOCS_OUT], cwd=REPO, check=True)
    (REPO / REVIEW_OUT).write_text("\n".join(tsv) + "\n")


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--offline", action="store_true", help="use only the shared cache")
    ap.add_argument("--dry-run", action="store_true", help="print the overlays, write nothing")
    a = ap.parse_args(argv)
    entities = _match.load_entities()
    orgs = {k: v for k, v in entities.items() if is_org(v)}
    qids = sorted({(v.get("external_ids") or {}).get("wikidata") for v in orgs.values()} - {None})
    wds = wikidata(qids, a.offline)
    zpath = snapshot_zip(a.offline)
    snapshot = re.search(r"\d{4}-\d{2}-\d{2}", zpath.name).group(0)
    keys = {key(n) for v in orgs.values() for n in _match.entity_names(v)} - {""}
    numbers = {n for w in wds.values() for n in w["p2622"]}
    rows = filtered_rows(zpath, keys, numbers)
    accepted, review, stats = match(orgs, wds, rows)
    write(accepted, review, zpath.name, snapshot, a.dry_run)
    held = len({x["entity"] for x in review})
    print(f"companies-house: {stats['orgs']} organisations checked ({stats['uk_linked']} UK-linked), "
          f"{len(accepted)} matched, {len(review)} review rows for {held} entities", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
