#!/usr/bin/env python3
"""CourtListener re-sweep (SRC-011, SRC-013, SRC-014; ADR-005/006/008; ticket 25).

Writes three overlay files (package creeps):

  courtlistener_ids.cue        external_ids.courtlistener = a CourtListener
                               DOCKET id, on entities that are named parties
                               (plus the six legacy opinion-cluster documents)
  courtlistener_documents.cue  key filings (complaints, orders, opinions) as
                               #Document, doc_type "court_filing"; IDs, dates
                               and one-line descriptions only, never text
  courtlistener_evidence.cue   evidence citations from party entities to the
                               filings of their dockets

and prints a review report (dockets, filings, matched and unmatched parties)
for the ticket Comments.

Matching is conservative: party names (CourtListener `parties` API, or the
two sides of the case name when a docket has no party list) are matched
against entity names and aliases with scripts/_match.py, exact or alias tier
only. A party's middle initials are dropped as an extra source alias
("Todd W. Blanche" -> "Todd Blanche"). Fuzzy hits are reported, never
written. Parties sued only "in their official capacity" are reported, not
linked. Organisation parties whose filed name differs from the entity name
are linked only through REVIEWED_PARTIES below (human-checked).

An entity that is a party in several dockets gets the docket that comes
first in DOCKETS (external_ids.courtlistener is a single string); every
docket still contributes evidence citations.

Parties not in the graph are reported only. This script never creates
entities or candidates (ADR-006: dockets are not a candidate feed).

Token: read ONLY from the COURTLISTENER_TOKEN environment variable
(`just courtlistener` loads it from a local env file outside the repo).
It is never printed, logged or written. The API allows ~5 requests/minute,
so requests are spaced MIN_INTERVAL apart and every response is cached under
.cache/courtlistener/ (gitignored); a re-run only fetches what is missing.
Use --refresh to ignore the cache for docket metadata and recent entries.

Usage: just courtlistener [--dry-run] [--refresh] [--offline]
"""
import argparse
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _cache  # noqa: E402
from _match import Matcher, cue_export, entity_names  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
CACHE = _cache.cache_dir("courtlistener")
API = "https://www.courtlistener.com/api/rest/v4/"
UA = "unify-graph-research/1.0"
PARTY_PAGES = 5  # 20 parties a page; big dockets list dozens of intervenors
MIN_INTERVAL = 13.0  # seconds; the API throttles tokens at 5 requests/minute
SWEPT = time.strftime("%Y-%m-%d")

# ── what to sweep ────────────────────────────────────────────────

# Opinion clusters registered before this sweep. Resolved to their dockets
# and re-swept; the documents stay registered under their legacy keys.
LEGACY_CLUSTERS = {
    "brown_v_maxwell": ("4636340", "Brown v. Maxwell; Dershowitz v. Giuffre — unsealed Epstein documents. Foundation for EFTA release.",
                        {"maxwell": True, "dershowitz": True, "virginia_giuffre": True, "epstein": True}),
    "giuffre_v_maxwell_sdny": ("7322971", "Giuffre v. Maxwell (15 Civ. 7433 SDNY) — civil case that produced most EFTA documents.",
                               {"maxwell": True, "virginia_giuffre": True, "epstein": True, "sigrid_mccawley": True}),
    "giuffre_v_maxwell_unsealing": ("7331533", "Giuffre v. Maxwell (unsealing order) — released documents to public.",
                                    {"maxwell": True, "virginia_giuffre": True, "epstein": True}),
    "us_v_maxwell": ("10119519", "United States v. Maxwell — criminal conviction appeal. Affirmed 20-year sentence.",
                     {"maxwell": True, "epstein": True, "virginia_giuffre": True}),
    "doe_v_epstein": ("2299116", "Jane Doe No. 5 v. Epstein — early victim civil case challenging NPA deal.",
                      {"epstein": True, "acosta": True, "brad_edwards": True}),
    "edwards_v_epstein": ("3154033", "Bradley J. Edwards v. Jeffrey Epstein — victims' attorney case.",
                          {"brad_edwards": True, "epstein": True}),
}

# Dockets in priority order (first docket wins external_ids.courtlistener).
# Either a docket id, or a RECAP search that must return exactly one docket.
DOCKETS = [
    {"key": "us_v_maxwell_sdny", "id": "17318376", "src": "SRC-014"},
    {"key": "giuffre_v_maxwell", "id": "4355835", "src": "SRC-011",
     "caption": "Giuffre v. Maxwell (now Blatchford v. Maxwell)"},
    {"key": "doe_v_us_cvra", "id": "4502088", "src": "SRC-013"},
    {"key": "maxwell_2255", "search": 'docketNumber:"25-cv-10468" AND court_id:nysd', "src": "SRC-014"},
    {"key": "maxwell_ca2", "search": 'docketNumber:"22-1426" AND court_id:ca2', "src": "SRC-014"},
    {"key": "maxwell_scotus", "search": 'docketNumber:"24-1073" AND court_id:scotus', "src": "SRC-014"},
    {"key": "doe_v_jpmorgan", "id": "65894178", "src": "SRC-011"},
    {"key": "phang_v_blanche", "id": "73246595", "src": "SRC-011"},
    {"key": "new_mexico_v_doj", "id": "73721948", "src": "SRC-011"},
    {"key": "doe_v_firstbank", "id": "73529283", "src": "SRC-011"},
    {"key": "black_v_house_oversight", "id": "74743039", "src": "SRC-011"},
    {"key": "black_v_garcia", "id": "75072184", "src": "SRC-011"},
]

# Key filings: (docket key, entry number, short label). Complaints, orders,
# opinions only. The description is built from the label plus case data;
# the docket text itself is not stored.
KEY_FILINGS = [
    ("us_v_maxwell_sdny", 869, "Opinion & Order denying Maxwell's 28 U.S.C. § 2255 petition"),
    ("maxwell_2255", 1, "Maxwell's pro se motion under 28 U.S.C. § 2255"),
    ("maxwell_ca2", 120, "Order denying rehearing en banc of the affirmance of Maxwell's conviction"),
    ("giuffre_v_maxwell", 1, "Complaint"),
    ("giuffre_v_maxwell", 1367, "Opinion and Order granting the Government's motion for disclosure under the EFTA"),
    ("giuffre_v_maxwell", 1371, "Order on the Objecting Doe Submissions"),
    ("doe_v_us_cvra", 1, "Emergency petition under the Crime Victims' Rights Act"),
    ("doe_v_us_cvra", 435, "Opinion and Order finding the non-prosecution agreement violated the CVRA"),
    ("doe_v_us_cvra", 478, "Opinion and Order closing the case"),
    ("doe_v_jpmorgan", 1, "Complaint"),
    ("phang_v_blanche", 1, "Complaint to enforce the Epstein Files Transparency Act"),
    ("phang_v_blanche", 65, "Memorandum Opinion"),
    ("new_mexico_v_doj", 1, "Complaint"),
    ("doe_v_firstbank", 1, "Complaint"),
    ("doe_v_firstbank", 87, "Opinion and Order granting class certification"),
    ("black_v_house_oversight", 1, "Complaint"),
    ("black_v_garcia", 1, "Complaint"),
]

# Human-reviewed links for parties whose filed name differs from the entity
# name: (docket key, party name as filed) -> entity id.
REVIEWED_PARTIES = {
    ("doe_v_jpmorgan", "JP Morgan Chase & Co."): "jp_morgan",
    ("doe_v_jpmorgan", "JPMorgan Chase Bank, N.A."): "jp_morgan",
    ("doe_v_jpmorgan", "James Edward Staley"): "jes_staley",  # third-party defendant
    ("maxwell_ca2", "Ghislaine Maxwell, AKA Sealed Defendant 1"): "maxwell",
}

# Human-reviewed party links that the current party list cannot show:
# (docket key or LEGACY_CLUSTERS key, entity id, reason).
REVIEWED_LINKS = [
    ("giuffre_v_maxwell", "virginia_giuffre",
     "original plaintiff; caption substituted to her estate's administrator (Dkt 1370)"),
    ("edwards_v_epstein", "brad_edwards", "named party in the caption (Bradley J. Edwards)"),
]


# ── HTTP + cache ─────────────────────────────────────────────────

class Client:
    def __init__(self, token, offline=False, refresh=False):
        self.token = token
        self.offline = offline
        self.refresh = refresh
        self.last = 0.0
        self.fetched = 0
        CACHE.mkdir(parents=True, exist_ok=True)

    def get(self, path, params, volatile=False):
        """GET API+path?params, cached. `volatile` responses are re-fetched
        with --refresh."""
        qs = urllib.parse.urlencode(sorted(params.items()))
        key = hashlib.sha256(f"{path}?{qs}".encode()).hexdigest()[:24]
        f = CACHE / f"{key}.json"
        if f.exists() and not (volatile and self.refresh):
            return json.loads(f.read_text())
        if self.offline:
            raise SystemExit(f"courtlistener: --offline and no cache for {path}?{qs}")
        url = API + path + ("?" + qs if qs else "")
        for attempt in range(16):
            wait = self.last + MIN_INTERVAL - time.time()
            if wait > 0:
                time.sleep(wait)
            req = urllib.request.Request(url, headers={
                "Authorization": "Token " + self.token,
                "User-Agent": UA, "Accept": "application/json"})
            self.last = time.time()
            try:
                with urllib.request.urlopen(req, timeout=60) as r:
                    data = json.load(r)
                break
            except urllib.error.HTTPError as e:
                if e.code == 429 and attempt < 15:
                    body = e.read().decode("utf-8", "replace")
                    m = re.search(r"available in (\d+) seconds", body)
                    secs = max(int(m.group(1)) + 2, 15) if m else 65
                    print(f"  throttled; waiting {secs}s", file=sys.stderr)
                    time.sleep(secs)
                    continue
                # Never echo request headers; the URL carries no secret.
                raise SystemExit(f"courtlistener: HTTP {e.code} for {path}?{qs}")
        self.fetched += 1
        f.write_text(json.dumps(data, sort_keys=True))
        return data

    def all_pages(self, path, params, volatile=False, limit=10):
        """Follow the API's `next` links (cursor or page) for up to `limit` pages."""
        out, p = [], dict(params)
        for _ in range(limit):
            d = self.get(path, p, volatile)
            out += d.get("results", [])
            nxt = d.get("next")
            if not nxt:
                break
            p = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(nxt).query))
        return out


# ── sweep ────────────────────────────────────────────────────────

DOCKET_FIELDS = "id,case_name,docket_number,court_id,date_filed,date_terminated,date_modified"


def resolve_docket(cl, spec):
    if "id" in spec:
        return spec["id"], None
    d = cl.get("search/", {"type": "r", "q": spec["search"]})
    ids = sorted({str(r["docket_id"]) for r in d.get("results", [])})
    if len(ids) == 1:
        return ids[0], None
    return None, f"search {spec['search']!r} returned {len(ids)} dockets {ids[:5]}"


def party_names_from_caption(case_name):
    parts = re.split(r"\s+v\.?\s+", case_name or "", maxsplit=1, flags=re.I)
    return [{"name": p.strip(), "party_types": [], "from_caption": True}
            for p in parts if p.strip()]


def drop_initials(name):
    toks = name.split()
    kept = [t for t in toks if not re.fullmatch(r"[A-Za-z]\.?", t)]
    return " ".join(kept) if len(kept) >= 2 and len(kept) < len(toks) else None


def official_capacity(p):
    return any("official capacity" in (pt.get("extra_info") or "").lower()
               for pt in p.get("party_types") or [])


def sweep(cl):
    dockets = {}
    for spec in DOCKETS:
        did, err = resolve_docket(cl, spec)
        if err:
            dockets[spec["key"]] = {"spec": spec, "error": err}
            continue
        meta = cl.get(f"dockets/{did}/", {"fields": DOCKET_FIELDS}, volatile=True)
        parties = cl.all_pages("parties/", {"docket": did, "fields": "name,party_types"},
                               limit=PARTY_PAGES)
        recent = cl.get("docket-entries/", {
            "docket": did, "order_by": "-date_filed",
            "fields": "entry_number,date_filed,description"}, volatile=True).get("results", [])
        dockets[spec["key"]] = {"spec": spec, "id": did, "meta": meta,
                                "parties": parties or party_names_from_caption(meta.get("case_name")),
                                "recent": recent[:10]}
    legacy = {}
    for key, (cluster, _, _) in LEGACY_CLUSTERS.items():
        c = cl.get(f"clusters/{cluster}/", {"fields": "id,case_name,docket,date_filed"})
        m = re.search(r"/dockets/(\d+)/", c.get("docket") or "")
        legacy[key] = {"cluster": cluster, "docket": m.group(1) if m else None,
                       "case_name": c.get("case_name"), "date_filed": c.get("date_filed")}
    filings = {}
    for dkey, num, label in KEY_FILINGS:
        d = dockets.get(dkey)
        if not d or "id" not in d:
            continue
        res = cl.get("docket-entries/", {
            "docket": d["id"], "entry_number": str(num),
            "fields": "entry_number,date_filed,description"}).get("results", [])
        # Guard: an ignored filter would return some other entry.
        res = [r for r in res if r.get("entry_number") == num]
        filings[(dkey, num)] = res[0] if res else None
    return dockets, legacy, filings


def match_parties(dockets, ents):
    """-> links {eid: [(dkey, party name, method)]}, unmatched [(dkey, name, why)]"""
    links, unmatched = {}, []
    for dkey, d in dockets.items():
        if "id" not in d:
            continue
        recs = [p for p in d["parties"] if p.get("name")]
        hits = {}
        for (rk, pname), eid in REVIEWED_PARTIES.items():
            if rk == dkey and any(p["name"] == pname for p in recs):
                hits[pname] = (eid, "reviewed")
        m = Matcher(recs, lambda p: [p["name"]] + [x for x in [drop_initials(p["name"])] if x],
                    ident=lambda p: p["name"])
        for eid in sorted(ents):
            hit, _ = m.match_one(entity_names(ents[eid]))
            if not hit:
                continue
            p = hit.record
            if hit.method == "fuzzy":
                unmatched.append((dkey, p["name"], f"fuzzy {hit.score:.2f} to {eid}; not linked"))
                continue
            if official_capacity(p):
                unmatched.append((dkey, p["name"], f"{eid}, official capacity only; not linked"))
                hits.setdefault(p["name"], (None, "official"))
                continue
            hits.setdefault(p["name"], (eid, hit.method + (" (caption)" if p.get("from_caption") else "")))
        for rk, eid, why in REVIEWED_LINKS:
            if rk == dkey and eid in ents:
                links.setdefault(eid, []).append((dkey, "(reviewed)", why))
        for p in recs:
            h = hits.get(p["name"])
            if h and h[0]:
                links.setdefault(h[0], []).append((dkey, p["name"], h[1]))
            elif not h:
                roles = ",".join(sorted({pt.get("name", "") for pt in p.get("party_types") or []}))
                unmatched.append((dkey, p["name"], roles or "caption"))
    return links, unmatched


# ── output ───────────────────────────────────────────────────────

def q(s):
    return json.dumps(s, ensure_ascii=False)


def doc_id(d, num):
    return f"CL-{d['id']}-{num}"


def write(dockets, legacy, filings, links, unmatched, dry_run):
    prov = ("// GENERATED by scripts/courtlistener_sweep.py; do not edit by hand. Run `just courtlistener`.\n"
            f"// Source: CourtListener REST API v4 (SRC-011/013/014). Swept {SWEPT}.\n")

    # external ids: first docket in DOCKETS order where the entity is a party
    for lk, eid, why in REVIEWED_LINKS:
        if lk in legacy and legacy[lk]["docket"]:
            links.setdefault(eid, []).append((lk, "(reviewed)", why))
    order = [s["key"] for s in DOCKETS] + list(LEGACY_CLUSTERS)

    def did_of(k):
        return dockets[k]["id"] if k in dockets else legacy[k]["docket"]

    def case_of(k):
        return dockets[k]["meta"]["case_name"] if k in dockets else legacy[k]["case_name"]

    ext = {}
    for eid, ls in links.items():
        dkey = sorted(ls, key=lambda t: order.index(t[0]))[0][0]
        ext[eid] = (did_of(dkey), dkey, ls)

    ids = [prov, "// external_ids.courtlistener is a CourtListener DOCKET id, set only on",
           "// entities that are named parties (first docket in the sweep's priority order).",
           "// The legacy documents below are opinion clusters registered before ticket 25.",
           "package creeps", "", "documents: {"]
    for key, (cluster, desc, mentions) in LEGACY_CLUSTERS.items():
        lg = legacy[key]
        src = f"CourtListener cluster {cluster}" + (f", docket {lg['docket']}" if lg["docket"] else "")
        ids += [f"\t{key}: {{",
                f"\t\tdescription: {q(desc)}",
                '\t\tdoc_type:    "court_filing"',
                f"\t\tsource:      {q(src)}"]
        if lg.get("date_filed"):
            ids.append(f"\t\tdate:        {q(lg['date_filed'])}")
        ids += ["\t\tmentions: {" + ", ".join(f"{k}: true" for k in mentions) + "}", "\t}"]
    ids += ["}", "", "entities: {"]
    for eid, (did, dkey, ls) in sorted(ext.items()):
        cases = sorted({case_of(k) for k, _, _ in ls})
        ids.append(f"\t// party in: {'; '.join(cases)}")
        ids.append(f'\t{eid}: external_ids: courtlistener: "{did}"')
    ids += ["}", ""]

    docs = [prov, "// Key filings (complaints, orders, opinions) as #Document. IDs are",
            "// CL-<docket id>-<entry number>. No filing text is stored.",
            "package creeps", "", "documents: {"]
    evid = {}
    registered = []
    for dkey, num, label in KEY_FILINGS:
        e = filings.get((dkey, num))
        d = dockets.get(dkey)
        if not e or not d or "id" not in d:
            continue
        meta = d["meta"]
        did = doc_id(d, num)
        parties = sorted({eid for eid, ls in links.items() if any(k == dkey for k, _, _ in ls)})
        desc = f"{d['spec'].get('caption') or meta['case_name']}, {meta['docket_number']} ({meta['court_id'].upper()}), Dkt {num}: {label}"
        docs += [f"\t{q(did)}: {{",
                 f"\t\tdescription: {q(desc)}",
                 '\t\tdoc_type:    "court_filing"',
                 f'\t\tsource:      {q("CourtListener docket " + d["id"] + " (" + d["spec"]["src"] + ")")}',
                 f"\t\tdate:        {q(e['date_filed'])}",
                 "\t\tmentions: {" + ", ".join(f"{k}: true" for k in parties) + "}",
                 "\t}"]
        registered.append((did, desc, e["date_filed"]))
        for eid in parties:
            evid.setdefault(eid, []).append(did)
    for eid, ls in sorted(links.items()):
        for k, _, _ in ls:
            if k in LEGACY_CLUSTERS:
                evid.setdefault(eid, []).append(k)
    docs += ["}", ""]

    ev = [prov, "// Evidence citations: each party entity cites the key filings of its dockets.",
          "package creeps", "", "entities: {"]
    for eid in sorted(evid):
        ev.append(f"\t{eid}: evidence: {{" + ", ".join(f'{q(x)}: "court_filing"' for x in evid[eid]) + "}")
    ev += ["}", ""]

    # report
    print("## dockets")
    for dkey, d in dockets.items():
        if "id" not in d:
            print(f"- {dkey}: UNRESOLVED ({d['error']})")
            continue
        m = d["meta"]
        last = d["recent"][0]["date_filed"] if d["recent"] else "none in RECAP"
        print(f"- {dkey}: {m['case_name']}, {m['docket_number']} ({m['court_id']}), docket {d['id']}, "
              f"filed {m['date_filed']}, latest RECAP entry {last}, parties {len(d['parties'])}")
    print("\n## legacy clusters -> dockets")
    for k, lg in legacy.items():
        print(f"- {k}: cluster {lg['cluster']} -> docket {lg['docket']} ({lg['case_name']})")
    print(f"\n## external ids ({len(ext)})")
    for eid, (did, dkey, ls) in sorted(ext.items()):
        print(f"- {eid}: {did} ({dkey}); via " + "; ".join(f"{k}: {n} [{how}]" for k, n, how in ls))
    print(f"\n## filings registered ({len(registered)})")
    for did, desc, date in registered:
        print(f"- {did} {date}: {desc}")
    missing = [(k, n) for k, n, _ in KEY_FILINGS if not filings.get((k, n))]
    if missing:
        print(f"\n## key filings not found ({len(missing)}): {missing}")
    print(f"\n## unmatched / not linked parties ({len(unmatched)})")
    for dkey, n, why in unmatched:
        print(f"- {dkey}: {n} [{why}]")
    print("\n## recent RECAP entries")
    for dkey, d in dockets.items():
        for e in d.get("recent", [])[:5]:
            print(f"- {dkey} #{e.get('entry_number')} {e.get('date_filed')}: {(e.get('description') or '')[:140]}")

    if dry_run:
        return
    (REPO / "courtlistener_ids.cue").write_text("\n".join(ids))
    (REPO / "courtlistener_documents.cue").write_text("\n".join(docs))
    (REPO / "courtlistener_evidence.cue").write_text("\n".join(ev))
    print(f"\nwrote courtlistener_ids.cue ({len(ext)} ids), courtlistener_documents.cue "
          f"({len(registered)} filings), courtlistener_evidence.cue ({len(evid)} entities)")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dry-run", action="store_true", help="report only; write nothing")
    ap.add_argument("--refresh", action="store_true", help="re-fetch docket metadata and recent entries")
    ap.add_argument("--offline", action="store_true", help="use the cache only")
    args = ap.parse_args()
    token = os.environ.get("COURTLISTENER_TOKEN", "").strip()
    if not token and not args.offline:
        raise SystemExit("courtlistener: COURTLISTENER_TOKEN is not set. Run `just courtlistener`, "
                         "which loads it from a local env file outside the repo (mode 600).")
    cl = Client(token, offline=args.offline, refresh=args.refresh)
    ents = cue_export("entities")
    dockets, legacy, filings = sweep(cl)
    links, unmatched = match_parties(dockets, ents)
    write(dockets, legacy, filings, links, unmatched, args.dry_run)
    print(f"\n({cl.fetched} API requests this run)", file=sys.stderr)


if __name__ == "__main__":
    main()
