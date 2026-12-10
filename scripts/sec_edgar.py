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

Review decisions (reconcile_review.sec in reconcile_review.cue) are applied
through reconcile_common.py, as in the other reconcile scripts: `confirmed`
wins, `rejected` CIKs are never used, `none` means no CIK and no search, and a
CIK already in sec_ids.cue is kept. The write is refused if it would change or
drop an accepted CIK without a review entry. sec_ids.cue is the only SEC
overlay.

Otherwise a CIK is written only when
  (a) Wikidata has exactly one P5531, the EDGAR submissions record for that
      CIK carries the entity's name (current or former name), and EDGAR's own
      exact match did not pick a different CIK; or
  (b) Wikidata has no P5531 and EDGAR has an exact, unique normalised match
      in an untruncated result list, for an entity that has a Wikidata QID
      and is not a ShellCompany/Foundation (generic names go to a human).
Everything else (disagreements, multi-CIK, fuzzy) is reported only.
Never creates entities or candidates.

The SEC requires a descriptive User-Agent. It is read ONLY from the
SEC_USER_AGENT environment variable (`just sec` loads it from
a local env file outside the repo). It is never printed, logged or written, and
is only needed when a response is not cached. Wikidata gets a generic
User-Agent.

Responses are cached under .cache/sec/ (gitignored), keyed by query or CIK.
--offline uses only the cache (Wikidata P5531 included) and never the network.
A missing response is skipped with a warning (ticket 54): an uncached name is
not searched, an uncached submissions record or Wikidata claim counts as
unknown. Accepted and confirmed CIKs are kept as usual, but no new CIK is
written for an entity whose evidence is incomplete. The header's
retrieval date is then the newest cache file read, not today.
--out-dir writes sec_ids.cue there instead (dry run).

Usage: just sec [--out-dir DIR]
       (or: SEC_USER_AGENT=... python3 -I scripts/sec_edgar.py [--out-dir DIR])
       python3 -I scripts/sec_edgar.py --offline [--out-dir DIR]   (cache only, no sec.env)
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
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _cache  # noqa: E402
from _match import Matcher, cue_export, names_agree, normalize  # noqa: E402
import reconcile_common as rc  # noqa: E402

SOURCE = "sec"        # reconcile_review section
FIELD = "sec_cik"     # external_ids field

REPO = Path(__file__).resolve().parent.parent
CACHE = _cache.cache_dir("sec")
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

_last = [0.0]
OFFLINE = [False]
_read_mtimes = []        # mtimes of cache files read (offline retrieval date)
_uncached_subs = set()   # CIKs whose submissions record was not cached (offline)


class CacheMiss(Exception):
    """--offline and no cached response."""


def warn(msg):
    print(f"warning: sec_edgar --offline: {msg}", file=sys.stderr)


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
        _read_mtimes.append(path.stat().st_mtime)
        return path.read_text(encoding="utf-8")
    if OFFLINE[0]:
        raise CacheMiss(f"no cached {kind} response for {key!r}")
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
    """EDGAR's ticker list, or None when --offline and it is not cached."""
    try:
        data = json.loads(sec_get(TICKERS_URL, "tickers", "company_tickers"))
    except CacheMiss as miss:
        warn(f"{miss}; matching on the name searches only")
        return None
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
    """The EDGAR submissions record, or None (404, or --offline and not cached)."""
    try:
        body = sec_get(SUBMISSIONS_URL.format(cik=cik), "submissions", cik)
    except CacheMiss as miss:
        if cik not in _uncached_subs:
            _uncached_subs.add(cik)
            warn(f"{miss}; its names are unknown")
        return None
    if not body:
        return None
    d = json.loads(body)
    biz = (d.get("addresses") or {}).get("business") or {}
    return {"name": d.get("name") or "",
            "former": [f.get("name") for f in d.get("formerNames") or [] if f.get("name")],
            "state": biz.get("stateOrCountry") or "", "city": biz.get("city") or "",
            "filings": len(((d.get("filings") or {}).get("recent") or {}).get("accessionNumber") or [])}


# ── Wikidata ─────────────────────────────────────────────────────

def _p5531(body, out):
    """Set out[QID] to its non-deprecated P5531 CIKs (empty set: no CIK)."""
    for q, ent in (json.loads(body).get("entities") or {}).items():
        claims = (ent.get("claims") or {}).get("P5531") or []
        out[q] = {pad(v) for c in claims if c.get("rank") != "deprecated"
                  for v in [((c.get("mainsnak") or {}).get("datavalue") or {}).get("value")] if v}


def wikidata_ciks(qids):
    """(P5531 values per QID, QIDs whose claims are unknown). Online: one
    wbgetentities call per 50 ids. Offline: every cached chunk, whatever its
    number, since adding a QID shifts the chunk boundaries; read oldest
    first, so a QID's newest cached claims win over a stale chunk's."""
    out, qids = {}, sorted(qids)
    if OFFLINE[0]:
        for path in sorted((CACHE / "wikidata").glob("p5531_*.json"), key=lambda p: p.stat().st_mtime):
            _read_mtimes.append(path.stat().st_mtime)
            _p5531(path.read_text(), out)
        unknown = set(qids) - set(out)
        if unknown:
            warn(f"no cached Wikidata claims for {sorted(unknown)}; no EDGAR-only CIK is written for them")
        return {q: v for q, v in out.items() if v}, unknown
    for i in range(0, len(qids), 50):
        chunk = qids[i:i + 50]
        path = CACHE / "wikidata" / f"p5531_{i // 50}.json"
        url = WD_API + "?" + urllib.parse.urlencode({
            "action": "wbgetentities", "ids": "|".join(chunk), "props": "claims", "format": "json"})
        req = urllib.request.Request(url, headers={"User-Agent": WD_UA})
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode()
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body)
        _p5531(body, out)
    return {q: v for q, v in out.items() if v}, set()


# ── main ─────────────────────────────────────────────────────────

def label(cik, sub):
    if not sub:
        return f"{cik} ({'submissions not cached' if cik in _uncached_subs else 'no submissions record'})"
    s = f"{cik} {sub['name']}"
    if sub["state"]:
        s += f" [{sub['city']}, {sub['state']}]"
    return s


@dataclass
class Sweep:
    org_ids: list    # Organization entity ids
    final: dict      # entity -> CIK to write
    comments: dict   # entity -> provenance lines
    decided: list
    human: list
    none: list
    stamp: str       # retrieval date for the header (UTC)


def sweep(ents, reviews, old):
    """Final CIKs for the Organization entities in `ents` under the review
    policy (reconcile_common.decide), plus the report lists."""
    _read_mtimes.clear()
    _uncached_subs.clear()
    orgs = {k: e for k, e in sorted(ents.items()) if "Organization" in (e.get("@type") or {})}
    qid = {k: (e.get("external_ids") or {}).get("wikidata") for k, e in orgs.items()}
    wd, wd_unknown = wikidata_ciks({q for q in qid.values() if q})

    base = tickers()
    found, human, none, decided = {}, [], [], []
    for eid, e in orgs.items():
        r = reviews.get(eid, {})
        rejected = set((r.get("rejected") or {}).keys())
        tag = f"{eid} ({e['name']}; {qid[eid] or 'no QID'})"
        # A review decision settles the entity; nothing is searched.
        if r.get("none"):
            decided.append(f"{tag}: none: {r['none']}")
            continue
        if r.get("confirmed"):
            c = r["confirmed"]
            decided.append(f"{tag}: confirmed {label(c, submissions(c))}")
            continue
        names = [e["name"]] + list(e.get("aliases") or [])
        recs, truncated, skipped = list(base or []), False, []
        for n in names:
            try:
                r1, c1 = efts(n)
                r2, c2 = browse(n)
            except CacheMiss as miss:
                warn(f"{miss}; {eid}: name {n!r} not searched")
                skipped.append(n)
                continue
            recs += r1 + r2
            truncated |= c2 >= BROWSE_COUNT
        recs = [x for x in recs if x["cik"] not in rejected]
        # Names are pre-cleaned (state tags, legal suffixes) on both sides.
        m = Matcher(recs, lambda r: [clean(r["name"])], ident=lambda r: r["cik"])
        hit, competing = m.match_one([clean(n) for n in names])
        exact = hit.record["cik"] if hit and hit.method in ("exact", "alias") else None
        # Every CIK whose cleaned name equals one of the entity's names (a tie included).
        exact_ciks = sorted({cik for n in names for cik in m.index.get(clean(n), {})})

        wciks = sorted(set(wd.get(qid[eid] or "", ())) - rejected)
        types = set(e.get("@type") or {})
        # Offline gaps: EDGAR uniqueness, or Wikidata having no CIK, is unproven.
        gaps = ([f"EDGAR search for {', '.join(map(repr, skipped))} not cached"] if skipped else []) \
            + (["EDGAR ticker list not cached"] if base is None else []) \
            + (["Wikidata claims not cached"] if qid[eid] in wd_unknown else [])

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
            elif gaps and old.get(eid) != c:
                # The disagreement check above ran on an incomplete search.
                human.append(f"{tag}: EDGAR + Wikidata agree on {label(c, sub)}; not written: "
                             + "; ".join(gaps))
            else:
                found[eid] = (c, f"EDGAR + Wikidata agree: {label(c, sub)}")
            continue
        # No Wikidata CIK.
        if exact:
            sub = submissions(exact)
            why = list(gaps)
            if not qid[eid]:
                why.append("no Wikidata QID to cross-check")
            if types & NO_AUTO_TYPES:
                why.append("generic shell/foundation name")
            if truncated:
                why.append("EDGAR prefix search truncated, uniqueness unproven")
            if why:
                human.append(f"{tag}: EDGAR exact match {label(exact, sub)}; not written: " + "; ".join(why))
            else:
                found[eid] = (exact, f"EDGAR exact unique match, no Wikidata P5531: {label(exact, sub)}")
        elif hit:
            human.append(f"{tag}: EDGAR fuzzy only: {label(hit.record['cik'], submissions(hit.record['cik']))} "
                         f"(score {hit.score:.2f})")
        elif competing:
            want = {clean(c) for c in competing}
            ciks = sorted({r["cik"] for r in recs if clean(r["name"]) in want})
            human.append(f"{tag}: EDGAR tie between {len(ciks)} records: "
                         + "; ".join(label(c, submissions(c)) for c in ciks[:6]))
        elif gaps:
            human.append(f"{tag}: no EDGAR match, but the offline search is incomplete: " + "; ".join(gaps))
        else:
            none.append(tag)

    # Final CIKs under the review policy (reconcile_common.decide).
    final, comments = {}, {}
    for eid in sorted(set(orgs) | set(old) | set(reviews)):
        r = reviews.get(eid, {})
        auto_cik, why = found.get(eid, (None, None))
        pick = rc.decide(eid, old.get(eid), auto_cik, r)
        if not pick:
            continue
        final[eid] = pick
        if r.get("confirmed") == pick:
            comments[eid] = [f"confirmed in reconcile_review.sec: {label(pick, submissions(pick))}"]
        elif auto_cik == pick:
            comments[eid] = [why]
        else:
            comments[eid] = [f"kept from the previous sec_ids.cue: {label(pick, submissions(pick))}"]
            if auto_cik:
                human.append(f"{eid}: kept {pick}, but the sweep now finds {auto_cik} ({why})")

    # Offline nothing is retrieved: the data dates from the newest cache file read.
    when = (datetime.fromtimestamp(max(_read_mtimes), timezone.utc) if OFFLINE[0] and _read_mtimes
            else datetime.now(timezone.utc))
    return Sweep(sorted(orgs), final, comments, decided, human, none, when.strftime("%Y-%m-%d"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", type=Path, help="dry run: write sec_ids.cue here instead of the repo")
    ap.add_argument("--offline", action="store_true",
                    help="use only .cache/sec; no network, no User-Agent needed")
    args = ap.parse_args()
    OFFLINE[0] = args.offline

    ents = cue_export("entities")
    reviews = rc.load_review(SOURCE)
    old = rc.accepted_ids(ents, FIELD)
    res = sweep(ents, reviews, old)
    header = [
        "GENERATED by scripts/sec_edgar.py; do not edit by hand.",
        "Source: SRC-019 SEC EDGAR (https://www.sec.gov/edgar), cross-checked against Wikidata P5531.",
        f"Retrieved {res.stamp}. CIKs on Organization entities only (ADR-006); review list in ticket 23.",
        "Review decisions live in reconcile_review.cue (reconcile_review.sec) and are copied here as comments.",
    ]
    text = rc.render_overlay(FIELD, header, res.final, reviews, set(res.org_ids) | set(res.final),
                             res.comments)

    print(f"## written ({len(res.final)})")
    for eid in sorted(res.final):
        print(f"- {eid}: {res.comments[eid][0]}")
    for title, rows in ((f"decided in reconcile_review.{SOURCE}", res.decided),
                        ("needs human", res.human), ("no CIK found", res.none)):
        print(f"\n## {title} ({len(rows)})")
        for row in rows:
            print(f"- {row}")
    try:
        path = rc.write_outputs(REPO / "sec_ids.cue", text, old=old, new=res.final, reviews=reviews,
                                out_dir=args.out_dir)
    except rc.ReviewGuardError as err:
        print(f"\nERROR: {err}", file=sys.stderr)
        return 2
    print(f"\nwrote {path} ({len(res.final)} ids)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
