#!/usr/bin/env python3
"""SEC EDGAR CIK overlay for organisations (SRC-019, ADR-006; ticket 23).

Writes sec_ids.cue (package creeps) with external_ids.sec_cik on
Organization entities, and prints a review report for the ticket Comments.

Sources:
  EDGAR (primary)   company_tickers.json, EDGAR company search
                    (efts search-index + browse-edgar prefix search) and
                    data.sec.gov/submissions/CIK##########.json (current and
                    former names, business address).
  Wikidata (check)  P5531 (CIK) on the organisation QIDs already in the graph
                    (wbgetentities; deprecated-rank values ignored).

A CIK is written only when
  (a) Wikidata has exactly one P5531, the EDGAR submissions record for that
      CIK carries the entity's name (current or former name), and EDGAR's own
      exact match did not pick a different CIK; or
  (b) Wikidata has no P5531 and EDGAR has an exact, unique normalised match
      in an untruncated result list, for an entity that has a Wikidata QID
      and is not a ShellCompany/Foundation (generic names go to a human).
Everything else (disagreements, multi-CIK, fuzzy, held) is reported only.
Never creates entities or candidates.

The SEC requires a descriptive User-Agent. It is read ONLY from the
SEC_USER_AGENT environment variable (`just sec` loads it from
a local env file outside the repo). It is never printed, logged or written.
Wikidata gets a generic User-Agent.

Responses are cached under .cache/sec/ (gitignored), keyed by query or CIK.

Usage: just sec            (or: SEC_USER_AGENT=... python3 -I scripts/sec_edgar.py [--dry-run])
"""
import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _match import Matcher, cue_export, names_agree, normalize  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
CACHE = REPO / ".cache" / "sec"
WD_UA = "unify-graph-research/1.0"
MIN_INTERVAL = 0.15  # seconds between SEC requests (< 10 req/s)
BROWSE_COUNT = 100

TICKERS_URL = "https://www.sec.gov/files/company_tickers.json"
EFTS_URL = "https://efts.sec.gov/LATEST/search-index?keysTyped={q}"
BROWSE_URL = ("https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany&company={q}"
              "&type=&dateb=&owner=include&count=%d&output=atom" % BROWSE_COUNT)
SUBMISSIONS_URL = "https://data.sec.gov/submissions/CIK{cik}.json"
WD_API = "https://www.wikidata.org/w/api.php"

# Legal-form suffixes only. "co", "company", "group", "holdings", "capital",
# "management" are kept on purpose so subsidiaries and funds don't collapse
# onto the parent's name.
LEGAL = {"inc", "corp", "corporation", "llc", "ltd", "limited", "plc", "lp",
         "llp", "ag", "sa", "nv", "the"}
STATE_TAG = re.compile(r"/[A-Za-z]{2,3}/?\s*$")
NO_AUTO_TYPES = {"ShellCompany", "Foundation"}

# Entities whose EDGAR/Wikidata agreement still needs a human, with why.
HOLD = {
    "highbridge_capital": "the exact hit is a Cayman fund vehicle (Highbridge Capital Corporation), not necessarily the manager Highbridge Capital Management.",
    "victoria_secret": "graph entity is the pre-2021 L Brands subsidiary; CIK 1856437 is the 2021 spin-off Victoria's Secret & Co.",
}

_last = [0.0]


def ua():
    v = os.environ.get("SEC_USER_AGENT", "").strip()
    if not v:
        sys.exit("sec_edgar: SEC_USER_AGENT is not set. Run `just sec`, which loads it "
                 "from a local env file outside the repo (see the recipe).")
    return v


def cache_name(kind, key):
    return CACHE / kind / (re.sub(r"[^A-Za-z0-9._-]+", "_", key)[:120] + ".cache")


def sec_get(url, kind, key):
    path = cache_name(kind, key)
    if path.exists():
        return path.read_text(encoding="utf-8")
    wait = MIN_INTERVAL - (time.monotonic() - _last[0])
    if wait > 0:
        time.sleep(wait)
    req = urllib.request.Request(url, headers={"User-Agent": ua(), "Accept-Encoding": "identity"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        _last[0] = time.monotonic()
        if e.code == 404:
            body = ""
        elif e.code == 403:
            sys.exit(f"sec_edgar: SEC returned 403 for a {kind} request; stopping.")
        else:
            raise
    _last[0] = time.monotonic()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding="utf-8")
    return body


def pad(cik):
    return str(int(cik)).zfill(10)


def clean(name):
    """Strip EDGAR state tags (/NY/) and legal-form suffixes, then normalise."""
    s = STATE_TAG.sub("", name or "").strip()
    toks = normalize(s).split()
    while toks and toks[-1] in LEGAL:
        toks.pop()
    while toks and toks[0] == "the":
        toks.pop(0)
    return " ".join(toks)


# ── EDGAR ────────────────────────────────────────────────────────

def tickers():
    data = json.loads(sec_get(TICKERS_URL, "tickers", "company_tickers"))
    return [{"cik": pad(r["cik_str"]), "name": r["title"], "via": "tickers"} for r in data.values()]


def efts(q):
    body = sec_get(EFTS_URL.format(q=urllib.parse.quote(q)), "efts", q)
    hits = (json.loads(body or "{}").get("hits") or {}).get("hits") or []
    return [{"cik": pad(h["_id"]), "name": h["_source"]["entity"], "via": "search"} for h in hits], len(hits)


def browse(q):
    body = sec_get(BROWSE_URL.format(q=urllib.parse.quote_plus(q)), "browse", q)
    out = []
    if body.strip().startswith("<?xml"):
        ns = {"a": "http://www.w3.org/2005/Atom"}
        root = ET.fromstring(body.encode("latin-1", "replace"))
        for ent in root.findall("a:entry", ns):
            ci = ent.find(".//{*}company-info")
            if ci is None:
                continue
            cik, name = ci.findtext("{*}cik"), ci.findtext("{*}name")
            if cik and name:
                out.append({"cik": pad(cik), "name": name, "via": "search"})
        # Exactly one company matched: EDGAR returns that company's filings
        # feed instead, with company-info at feed level (entries are filings).
        top = root.find("{*}company-info")
        if not out and top is not None and top.findtext("{*}cik"):
            out.append({"cik": pad(top.findtext("{*}cik")), "name": top.findtext("{*}conformed-name")
                        or top.findtext("{*}name") or "", "via": "search"})
    return out, len(out)


def submissions(cik):
    body = sec_get(SUBMISSIONS_URL.format(cik=cik), "submissions", cik)
    if not body:
        return None
    d = json.loads(body)
    biz = (d.get("addresses") or {}).get("business") or {}
    return {"name": d.get("name") or "",
            "former": [f.get("name") for f in d.get("formerNames") or [] if f.get("name")],
            "state": biz.get("stateOrCountry") or "", "city": biz.get("city") or "",
            "filings": len(((d.get("filings") or {}).get("recent") or {}).get("accessionNumber") or [])}


# ── Wikidata ─────────────────────────────────────────────────────

def wikidata_ciks(qids):
    """P5531 values per QID, via wbgetentities (50 ids per call)."""
    out, qids = {}, sorted(qids)
    for i in range(0, len(qids), 50):
        chunk = qids[i:i + 50]
        url = WD_API + "?" + urllib.parse.urlencode({
            "action": "wbgetentities", "ids": "|".join(chunk), "props": "claims", "format": "json"})
        req = urllib.request.Request(url, headers={"User-Agent": WD_UA})
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode()
        path = CACHE / "wikidata" / f"p5531_{i // 50}.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body)
        for q, ent in (json.loads(body).get("entities") or {}).items():
            for c in (ent.get("claims") or {}).get("P5531") or []:
                v = ((c.get("mainsnak") or {}).get("datavalue") or {}).get("value")
                if v and c.get("rank") != "deprecated":
                    out.setdefault(q, set()).add(pad(v))
    return out


# ── main ─────────────────────────────────────────────────────────

def label(cik, sub):
    if not sub:
        return f"{cik} (no submissions record)"
    s = f"{cik} {sub['name']}"
    if sub["state"]:
        s += f" [{sub['city']}, {sub['state']}]"
    return s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    ua()  # fail early when unset

    ents = cue_export("entities")
    orgs = {k: e for k, e in sorted(ents.items()) if "Organization" in (e.get("@type") or {})}
    qid = {k: (e.get("external_ids") or {}).get("wikidata") for k, e in orgs.items()}
    wd = wikidata_ciks({q for q in qid.values() if q})

    base = tickers()
    auto, human, none = {}, [], []
    for eid, e in orgs.items():
        names = [e["name"]] + list(e.get("aliases") or [])
        recs, truncated = list(base), False
        for n in names:
            r1, c1 = efts(n)
            r2, c2 = browse(n)
            recs += r1 + r2
            truncated |= c2 >= BROWSE_COUNT
        # Names are pre-cleaned (state tags, legal suffixes) on both sides.
        m = Matcher(recs, lambda r: [clean(r["name"])], ident=lambda r: r["cik"])
        hit, competing = m.match_one([clean(n) for n in names])
        exact = hit.record["cik"] if hit and hit.method in ("exact", "alias") else None
        # Every CIK whose cleaned name equals one of the entity's names (a tie included).
        exact_ciks = sorted({cik for n in names for cik in m.index.get(clean(n), {})})

        wciks = sorted(wd.get(qid[eid] or "", ()))
        tag = f"{eid} ({e['name']}; {qid[eid] or 'no QID'})"
        types = set(e.get("@type") or {})

        if len(wciks) > 1:
            subs = [label(c, submissions(c)) for c in wciks]
            human.append(f"{tag}: Wikidata has {len(wciks)} CIKs: " + "; ".join(subs))
            continue
        if len(wciks) == 1:
            c = wciks[0]
            sub = submissions(c)
            sub_names = ([sub["name"]] + sub["former"]) if sub else []
            agree = bool(sub) and (names_agree(e["name"], sub_names)
                                   or bool({clean(n) for n in sub_names} & {clean(x) for x in names}))
            if exact_ciks and c not in exact_ciks:
                human.append(f"{tag}: disagreement: Wikidata {label(c, sub)}; EDGAR exact-name match(es): "
                             + "; ".join(label(x, submissions(x)) for x in exact_ciks[:6]))
            elif not agree:
                human.append(f"{tag}: Wikidata {label(c, sub)} but the EDGAR record's names "
                             f"({'; '.join(sub_names) or 'none'}) do not carry the entity name")
            elif eid in HOLD:
                human.append(f"{tag}: EDGAR and Wikidata agree on {label(c, sub)}, held: {HOLD[eid]}")
            else:
                auto[eid] = (c, f"EDGAR + Wikidata agree: {label(c, sub)}")
            continue
        # No Wikidata CIK.
        if exact:
            sub = submissions(exact)
            why = []
            if not qid[eid]:
                why.append("no Wikidata QID to cross-check")
            if types & NO_AUTO_TYPES:
                why.append("generic shell/foundation name")
            if truncated:
                why.append("EDGAR prefix search truncated, uniqueness unproven")
            if eid in HOLD:
                why.append(HOLD[eid])
            if why:
                human.append(f"{tag}: EDGAR exact match {label(exact, sub)}; not written: " + "; ".join(why))
            else:
                auto[eid] = (exact, f"EDGAR exact unique match, no Wikidata P5531: {label(exact, sub)}")
        elif hit:
            human.append(f"{tag}: EDGAR fuzzy only: {label(hit.record['cik'], submissions(hit.record['cik']))} "
                         f"(score {hit.score:.2f})")
        elif competing:
            want = {clean(c) for c in competing}
            ciks = sorted({r["cik"] for r in recs if clean(r["name"]) in want})
            human.append(f"{tag}: EDGAR tie between {len(ciks)} records: "
                         + "; ".join(label(c, submissions(c)) for c in ciks[:6]))
        else:
            none.append(tag)

    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    lines = [
        "// Generated by scripts/sec_edgar.py; do not edit by hand.",
        "// Source: SRC-019 SEC EDGAR (https://www.sec.gov/edgar), cross-checked against Wikidata P5531.",
        f"// Retrieved {stamp}. CIKs on Organization entities only (ADR-006); review list in ticket 23.",
        "package creeps",
        "",
        "entities: {",
    ]
    for eid, (cik, why) in sorted(auto.items()):
        lines.append(f"\t// {why}")
        lines.append(f'\t{eid}: external_ids: sec_cik: "{cik}"')
    lines += ["}", ""]

    print(f"## auto-written ({len(auto)})")
    for eid, (cik, why) in sorted(auto.items()):
        print(f"- {eid}: {why}")
    print(f"\n## needs human ({len(human)})")
    for h in human:
        print(f"- {h}")
    print(f"\n## no CIK found ({len(none)})")
    for n in none:
        print(f"- {n}")
    if args.dry_run:
        print("\n".join(lines))
        return
    (REPO / "sec_ids.cue").write_text("\n".join(lines))
    print(f"\nwrote sec_ids.cue ({len(auto)} ids)")


if __name__ == "__main__":
    main()
