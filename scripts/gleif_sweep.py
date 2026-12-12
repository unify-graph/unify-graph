#!/usr/bin/env python3
"""GLEIF LEI overlay and parent relationships for organisations (SRC-027, ticket 88).

Writes
  gleif_ids.cue            external_ids.lei on Organization entities
  gleif_documents.cue      one registry_record #Document per GLEIF relationship
                           record (direct or ultimate parent) whose child and
                           parent are both entities, plus connection evidence
  docs/sources/gleif-review.tsv
                           entities held back for human review (counts and
                           jurisdictions only; the candidate LEIs are printed)
and prints a report for the ticket Comments.

Sources:
  GLEIF API (primary)  api.gleif.org/api/v1: lei-records/<LEI>, the
                       lei-records?filter[entity.legalName|entity.names] search,
                       lei-records/<LEI>/direct-parent-relationship and
                       /ultimate-parent-relationship. No key; CC0.
  Wikidata (route)     P1278 (LEI) on the organisation QIDs already in the graph
                       (wbgetentities; deprecated-rank values ignored).
  SEC EDGAR (route)    the submissions record of the entity's sec_cik, read
                       from the shared SEC cache only (sec/submissions/, filled by
                       scripts/sec_edgar.py): current and former names and the
                       state or country of incorporation. Never fetched here.

Matching, identifier routes first. An LEI is written only when
  (a) Wikidata has exactly one P1278, the GLEIF record's names carry the
      entity's name or its EDGAR name, and the SEC route does not pick a
      different LEI; or
  (b) Wikidata has several, and exactly one of them is the SEC route's LEI; or
  (c) Wikidata has none, and the SEC route finds exactly one GLEIF record whose
      cleaned legal (or other) name equals the EDGAR name and whose
      jurisdiction agrees with the state or country of incorporation; or
Everything else goes to the review TSV: every name-only match (an exact
cleaned name, with the entity's country as a hint), ties and disagreements.
Annulled and duplicate registrations are never used.

Review decisions (reconcile_review.gleif in reconcile_review.cue) are applied
through reconcile_common.py: `confirmed` wins, `rejected` LEIs are never used,
`none` means no LEI and no search, an LEI already in gleif_ids.cue is kept,
and the write is refused if it would change or drop one without a review entry.

Relationships: for every written LEI, the direct and ultimate parent
relationship records. A record is used only when its parent LEI is another
entity's written LEI. It is registered as GLEIF-RR-<child LEI>-<parent LEI>
(one document when the direct and ultimate parent are the same). An existing
connection between the two (either direction) gets the document as evidence
only; otherwise the child gets a new connection to the parent (confidence
medium, rel_type financial, note "parent company (GLEIF)"). Only identifiers
and relationship facts are published; no addresses.

Responses are cached in the shared cache (gleif/), keyed by LEI or query.
--offline uses only the cache; a missing response counts as unknown and no
new LEI is written on incomplete evidence. --out-dir writes the outputs there
(dry run).

Usage: just gleif [--offline] [--out-dir DIR]
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional, Set

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _cache  # noqa: E402
import _docs  # noqa: E402
from _match import cue_export, names_agree, normalize  # noqa: E402
import reconcile_common as rc  # noqa: E402

SOURCE = "gleif"      # reconcile_review section
FIELD = "lei"         # external_ids field

REPO = Path(__file__).resolve().parent.parent
IDS_FILE = "gleif_ids.cue"
DOCS_FILE = "gleif_documents.cue"
REVIEW_TSV = Path("docs/sources/gleif-review.tsv")
CACHE = _cache.cache_dir("gleif")
SEC_CACHE = _cache.cache_dir("sec")
UA = "unify-graph-research/1.0"
API = "https://api.gleif.org/api/v1"
WD_API = "https://www.wikidata.org/w/api.php"
MIN_INTERVAL = 1.1  # GLEIF asks for at most 60 requests a minute

LEI_RE = re.compile(r"^[A-Z0-9]{18}[0-9]{2}$")
# Legal-form suffixes stripped before comparing names. "co", "company",
# "group", "holdings" stay, so a holding company and its operating
# subsidiary don't collapse onto one name.
LEGAL = {"inc", "incorporated", "corp", "corporation", "llc", "ltd", "limited", "plc",
         "lp", "llp", "ag", "sa", "nv", "the", "gmbh", "na"}
STATE_TAG = re.compile(r"/[A-Za-z]{2,3}/?\s*$")
NO_AUTO_TYPES = {"ShellCompany", "Foundation"}
BAD_REG = {"ANNULLED", "DUPLICATE"}
# Entity nationality (wikidata_bio.cue) -> ISO 3166 country of the GLEIF jurisdiction.
COUNTRY = {"United States": "US", "United Kingdom": "GB", "Switzerland": "CH",
           "Germany": "DE", "Canada": "CA", "Bermuda": "BM",
           "United States Virgin Islands": "VI", "France": "FR"}
# EDGAR non-US state codes seen on the graph's filers.
EDGAR_COUNTRY = {"X0": "GB", "V8": "CH", "2M": "DE", "A8": "CA", "D0": "BM"}

_last = [0.0]
OFFLINE = [False]
_read_mtimes: List[float] = []
_misses: List[str] = []


class CacheMiss(Exception):
    """--offline and no cached response."""


def clean(name: str) -> str:
    """Strip EDGAR state tags and legal-form suffixes, then normalise."""
    toks = normalize(STATE_TAG.sub("", name or "").strip()).split()
    while toks and toks[-1] in LEGAL:
        toks.pop()
    while toks and toks[0] == "the":
        toks.pop(0)
    return " ".join(toks)


def _key(s: str) -> str:
    return re.sub(r"[^A-Za-z0-9._-]+", "_", s)[:120]


def fetch(url: str, kind: str, key: str) -> Optional[str]:
    """Cached GET. Returns the body, or None for a 404 (cached as empty)."""
    path = CACHE / kind / (_key(key) + ".json")
    if path.exists():
        _read_mtimes.append(path.stat().st_mtime)
        body = path.read_text(encoding="utf-8")
        return body or None
    if OFFLINE[0]:
        _misses.append(f"{kind}/{key}")
        raise CacheMiss(f"no cached {kind} response for {key!r}")
    wait = MIN_INTERVAL - (time.monotonic() - _last[0])
    if wait > 0:
        time.sleep(wait)
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/vnd.api+json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        if e.code != 404:
            raise
        body = ""
    finally:
        _last[0] = time.monotonic()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding="utf-8")
    return body or None


# ── GLEIF ────────────────────────────────────────────────────────

@dataclass
class Rec:
    lei: str
    name: str
    names: List[str]          # legal name first, then other names
    jurisdiction: str         # e.g. "US-DE", "CH"
    country: str              # ISO country of the jurisdiction
    entity_status: str
    reg_status: str

    def label(self) -> str:
        s = f"{self.lei} {self.name} [{self.jurisdiction or '?'}]"
        if self.entity_status != "ACTIVE" or self.reg_status != "ISSUED":
            s += f" ({self.entity_status.lower()}, {self.reg_status.lower()})"
        return s


def _rec(d: dict) -> Rec:
    a = d["attributes"]
    ent = a["entity"]
    names = [ent["legalName"]["name"]] + [n["name"] for n in (ent.get("otherNames") or [])
                                          + (ent.get("transliteratedOtherNames") or []) if n.get("name")]
    jur = ent.get("jurisdiction") or ""
    country = jur.split("-")[0] if jur else ((ent.get("legalAddress") or {}).get("country") or "")
    return Rec(a["lei"], names[0], names, jur, country, ent.get("status") or "",
               (a.get("registration") or {}).get("status") or "")


_records: Dict[str, Optional[Rec]] = {}


def record(lei: str) -> Optional[Rec]:
    """The GLEIF LEI record, or None (unknown LEI, or not cached offline)."""
    if lei not in _records:
        try:
            body = fetch(f"{API}/lei-records/{lei}", "lei", lei)
        except CacheMiss:
            body = None
        _records[lei] = _rec(json.loads(body)["data"]) if body else None
    return _records[lei]


def search(name: str, by: str) -> List[Rec]:
    """GLEIF records by legal name (by="legalName") or any name (by="names").
    The server filter is looser than exact; callers compare clean() names."""
    q = urllib.parse.urlencode({f"filter[entity.{by}]": name, "page[size]": "100"})
    body = fetch(f"{API}/lei-records?{q}", "search", f"{by}_{name}")
    out = []
    for d in (json.loads(body).get("data") or []) if body else []:
        r = _rec(d)
        _records.setdefault(r.lei, r)
        if r.reg_status not in BAD_REG:
            out.append(r)
    return out


def parent_relationship(lei: str, kind: str) -> Optional[dict]:
    """The direct/ultimate parent relationship record's attributes, or None."""
    try:
        body = fetch(f"{API}/lei-records/{lei}/{kind}-parent-relationship", "rr", f"{lei}_{kind}")
    except CacheMiss:
        return None
    return json.loads(body)["data"]["attributes"] if body else None


# ── Wikidata P1278 and the SEC cache ─────────────────────────────

def wikidata_leis(qids: Set[str]) -> Dict[str, List[str]]:
    """{QID: non-deprecated P1278 values}; a QID absent from the result is unknown."""
    out: Dict[str, List[str]] = {}
    qids_l = sorted(qids)
    for i in range(0, len(qids_l), 50):
        chunk = qids_l[i:i + 50]
        url = WD_API + "?" + urllib.parse.urlencode({
            "action": "wbgetentities", "ids": "|".join(chunk), "props": "claims", "format": "json"})
        try:
            body = fetch(url, "wikidata", "p1278_" + "_".join(chunk))
        except CacheMiss:
            continue
        for q, ent in (json.loads(body or "{}").get("entities") or {}).items():
            claims = (ent.get("claims") or {}).get("P1278") or []
            out[q] = sorted({v for c in claims if c.get("rank") != "deprecated"
                             for v in [((c.get("mainsnak") or {}).get("datavalue") or {}).get("value")]
                             if v and LEI_RE.match(v)})
    return out


def sec_record(cik: str) -> Optional[dict]:
    """EDGAR names and incorporation from the shared SEC cache, or None."""
    path = SEC_CACHE / "submissions" / (str(int(cik)).zfill(10) + ".cache")
    if not path.exists() or not path.read_text(encoding="utf-8").strip():
        return None
    d = json.loads(path.read_text(encoding="utf-8"))
    return {"name": d.get("name") or "",
            "former": [f["name"] for f in d.get("formerNames") or [] if f.get("name")],
            "state": (d.get("stateOfIncorporation") or "").upper()}


def jurisdiction_ok(rec: Rec, sec: Optional[dict], country: Optional[str]) -> Optional[bool]:
    """Does the GLEIF jurisdiction agree with what the graph knows? None: unknown."""
    st = (sec or {}).get("state") or ""
    if re.fullmatch(r"[A-Z]{2}", st) and st not in EDGAR_COUNTRY and not st[0].isdigit():
        # A US state of incorporation (EDGAR uses two letters for US states).
        return rec.jurisdiction in (f"US-{st}", "US")
    want = EDGAR_COUNTRY.get(st) or country
    if not want:
        return None
    return rec.country == want


# ── decision ─────────────────────────────────────────────────────

@dataclass
class Outcome:
    lei: Optional[str] = None
    why: str = ""
    review: Optional[str] = None     # reason for the review list
    candidates: List[Rec] = field(default_factory=list)
    gaps: List[str] = field(default_factory=list)


def choose(entity: dict, wd: Optional[List[str]], sec: Optional[dict], rejected: Set[str]) -> Outcome:
    """The LEI for one Organization entity, or a review entry (rules a-c above).
    wd is None when the Wikidata claims are unknown (offline, not cached)."""
    names = [entity["name"]] + list(entity.get("aliases") or [])
    country = COUNTRY.get(entity.get("nationality") or "")
    gaps = [] if wd is not None else ["Wikidata claims not cached"]

    # SEC route: the EDGAR legal name, searched in GLEIF, checked on jurisdiction.
    sec_hits: List[Rec] = []
    sec_names: List[str] = []
    if sec:
        sec_names = [sec["name"]] + sec["former"]
        want = clean(sec["name"])
        try:
            found = search(STATE_TAG.sub("", sec["name"]).strip(), "legalName")
        except CacheMiss:
            found = []
            gaps.append("GLEIF search for the EDGAR name not cached")
        sec_hits = [r for r in found if r.lei not in rejected
                    and want in {clean(n) for n in r.names} and jurisdiction_ok(r, sec, country)]
    sec_lei = sec_hits[0].lei if len(sec_hits) == 1 else None

    wleis = [x for x in (wd or []) if x not in rejected]
    if len(wleis) > 1:
        if sec_lei and sec_lei in wleis:
            r = record(sec_lei)
            return Outcome(sec_lei, f"Wikidata lists {len(wleis)} LEIs; the SEC CIK's EDGAR name picks "
                                    f"{r.label() if r else sec_lei}")
        recs = [r for r in (record(x) for x in wleis) if r]
        return Outcome(review=f"Wikidata lists {len(wleis)} LEIs and the SEC route does not pick one",
                       candidates=recs, gaps=gaps)
    if len(wleis) == 1:
        lei = wleis[0]
        r = record(lei)
        if r is None:
            return Outcome(review=f"Wikidata LEI {lei} not found in GLEIF (or not cached)", gaps=gaps)
        if r.reg_status in BAD_REG:
            return Outcome(review=f"Wikidata LEI is {r.reg_status.lower()} in GLEIF", candidates=[r])
        if sec_lei and sec_lei != lei:
            return Outcome(review="Wikidata and the SEC CIK's EDGAR name disagree",
                           candidates=[r] + sec_hits)
        ours = {clean(n) for n in names + sec_names}
        agree = bool(ours & {clean(n) for n in r.names}) or names_agree(entity["name"], r.names) \
            or any(names_agree(n, r.names) for n in sec_names[:1])
        if not agree:
            return Outcome(review="Wikidata LEI's GLEIF names do not carry the entity or EDGAR name",
                           candidates=[r])
        how = "Wikidata P1278" + (" and the SEC CIK's EDGAR name agree" if sec_lei == lei else "")
        return Outcome(lei, f"{how}: {r.label()}")
    if wd is None and not sec_lei:
        return Outcome(review="Wikidata claims not cached", gaps=gaps)
    if sec_lei:
        return Outcome(sec_lei, f"SEC CIK's EDGAR name + jurisdiction, no Wikidata P1278: {sec_hits[0].label()}")
    if len(sec_hits) > 1:
        return Outcome(review="SEC CIK's EDGAR name matches several GLEIF records", candidates=sec_hits)

    # Name route.
    hits: Dict[str, Rec] = {}
    keys = {clean(n) for n in names} - {""}
    for n in names:
        try:
            found = search(n, "names")
        except CacheMiss:
            gaps.append(f"GLEIF name search for {n!r} not cached")
            continue
        for r in found:
            if r.lei not in rejected and keys & {clean(x) for x in r.names}:
                hits[r.lei] = r
    if not hits:
        return Outcome(gaps=gaps)
    # Name-only matches never enter the graph (ticket 88): they go to review,
    # with what the graph knows about the entity's country as a hint.
    local = [r for r in hits.values() if country and r.country == country]
    why = [f"{len(local)} of {len(hits)} exact-name records in {country}" if country
           else "entity country unknown"]
    if not (entity.get("external_ids") or {}).get("wikidata"):
        why.append("no Wikidata QID")
    if set(entity.get("@type") or {}) & NO_AUTO_TYPES:
        why.append("generic shell/foundation name")
    why += gaps
    return Outcome(review="name match only: " + "; ".join(why),
                   candidates=sorted(hits.values(), key=lambda r: r.lei))


# ── relationships ────────────────────────────────────────────────

def _date(s: Optional[str]) -> Optional[str]:
    return s[:10] if s else None


def relationships(final: Dict[str, str]) -> Dict[str, dict]:
    """{doc_id: {child, parent, kinds, attrs}} for parent records between entities."""
    by_lei: Dict[str, Set[str]] = {}
    for eid, lei in final.items():
        by_lei.setdefault(lei, set()).add(eid)
    out: Dict[str, dict] = {}
    for child, lei in sorted(final.items()):
        for kind in ("direct", "ultimate"):
            a = parent_relationship(lei, kind)
            if not a:
                continue
            plei = a["relationship"]["endNode"]["id"]
            for parent in sorted(by_lei.get(plei, ())):
                if parent == child:
                    continue
                did = f"GLEIF-RR-{lei}-{plei}"
                d = out.setdefault(did, {"child": child, "parent": parent, "child_lei": lei,
                                         "parent_lei": plei, "kinds": [], "attrs": a})
                d["kinds"].append(kind)
    return out


def _period(a: dict) -> Optional[dict]:
    for p in a["relationship"].get("periods") or []:
        if p.get("type") == "RELATIONSHIP_PERIOD":
            return p
    return None


def document(d: dict, ents: dict) -> dict:
    a = d["attrs"]
    rel = a["relationship"]
    kinds = " and ".join(d["kinds"])
    per = _period(a) or {}
    start, end = _date(per.get("startDate")), _date(per.get("endDate"))
    desc = (f"GLEIF relationship record: {ents[d['child']]['name']} (LEI {d['child_lei']}) "
            f"is consolidated by {ents[d['parent']]['name']} (LEI {d['parent_lei']}) as its "
            f"{kinds} parent; relationship status {rel.get('status', '').lower()}")
    if start:
        # The period the record reports, not when the ownership began.
        desc += f"; the record's relationship period starts {start}" + (f" and ends {end}" if end else "")
    reg = a.get("registration") or {}
    doc = {"description": desc, "doc_type": "registry_record",
           "source": "GLEIF Level 2 relationship record (accounting consolidation)",
           "url": f"{API}/lei-records/{d['child_lei']}/{d['kinds'][0]}-parent-relationship",
           "notes": (f"Relationship type {', '.join(sorted({rel.get('type', '')}))}; registration "
                     f"{(reg.get('status') or '').lower()}, corroboration "
                     f"{(reg.get('corroborationLevel') or '').lower()}; record last updated "
                     f"{_date(reg.get('lastUpdateDate'))}."),
           "mentions": {d["child"]: True, d["parent"]: True}}
    # No `date`: the reported period can start long after the ownership did,
    # so it would misplace the link on a timeline.
    return doc


# ── output ───────────────────────────────────────────────────────

def q(s: str) -> str:
    return json.dumps(s, ensure_ascii=False)


def _struct(d: dict) -> str:
    return "{" + ", ".join(f"{q(k) if not re.fullmatch(r'[A-Za-z_]\w*', k) else k}: "
                           f"{_struct(v) if isinstance(v, dict) else ('true' if v is True else q(v))}"
                           for k, v in sorted(d.items())) + "}"


def own_connections(repo: Path = REPO) -> Set[tuple]:
    """(child, parent) connections the previous gleif_documents.cue created, so a
    rerun re-creates them instead of mistaking them for curated connections."""
    path = repo / DOCS_FILE
    if not path.exists():
        return set()
    out = subprocess.run(_docs._cue_cmd() + ["export", DOCS_FILE, "-e", "entities"], cwd=repo,
                         check=True, capture_output=True, text=True)
    return {(c, p) for c, e in json.loads(out.stdout).items() for p in (e.get("connections") or {})}


def render_documents(header: List[str], rels: Dict[str, dict], ents: dict, foreign: Set[str],
                     ours: Set[tuple] = frozenset()) -> str:
    lines = [f"// {h}" for h in header] + ["package creeps", "", "documents: {"]
    for did in sorted(rels):
        doc = _docs.stub_or_mentions(did, document(rels[did], ents), foreign)
        lines.append(f"\t{q(did)}: {{")
        for k in ("description", "doc_type", "source", "url", "notes"):
            if k in doc:
                lines.append(f"\t\t{k}: {q(doc[k])}")
        lines.append(f"\t\tmentions: {_struct(doc['mentions'])}")
        lines.append("\t}")
    lines += ["}", "", "entities: {"]
    for did in sorted(rels):
        d = rels[did]
        c, p = d["child"], d["parent"]
        ev = _struct({did: "documentary"})
        cc = {x for x in ents[c].get("connections") or {} if (c, x) not in ours}
        pc = {x for x in ents[p].get("connections") or {} if (p, x) not in ours}
        if p in cc:
            lines.append(f"\t{c}: connection_details: {p}: evidence: {ev}")
        elif c in pc:
            lines.append(f"\t{p}: connection_details: {c}: evidence: {ev}")
        else:
            lines.append(f"\t{c}: connections: {p}: true")
            lines.append(f"\t{c}: connection_details: {p}: {{confidence: \"medium\", rel_type: \"financial\", "
                         f"evidence: {ev}, notes: \"parent company (GLEIF)\"}}")
    lines.append("}")
    return "\n".join(lines) + "\n"


def render_review(rows: List[tuple]) -> str:
    """The tracked review list. Candidate LEIs and legal names are left out: a
    namesake company is not to be tied to the graph in a published file. Run
    `just gleif --offline` for the candidates (printed, never written)."""
    out = ["# GENERATED by scripts/gleif_sweep.py. GLEIF LEI matches held back for human review (ticket 88).",
           "# Candidate LEIs are printed by `just gleif --offline`, not written here. Settle a row with a",
           "# confirmed/rejected/none entry in reconcile_review.gleif (reconcile_review.cue).",
           "# Columns: entity id, number of candidate records, their jurisdictions, reason.",
           "entity\tcandidates\tjurisdictions\treason"]
    for eid, o in rows:
        cs = o.candidates
        out.append("\t".join([eid, str(len(cs)),
                              "; ".join(sorted({r.jurisdiction or "?" for r in cs})) or "-",
                              o.review + (f" ({'; '.join(o.gaps)})" if o.gaps and o.gaps[0] not in o.review else "")]))
    return "\n".join(out) + "\n"


@dataclass
class Sweep:
    org_ids: List[str]
    final: Dict[str, str]
    comments: Dict[str, List[str]]
    review: List[tuple]
    decided: List[str]
    none: List[str]
    rels: Dict[str, dict]
    stamp: str


def sweep(ents: dict, reviews: dict, old: Dict[str, str]) -> Sweep:
    _read_mtimes.clear()
    _misses.clear()
    orgs = {k: e for k, e in sorted(ents.items()) if "Organization" in (e.get("@type") or {})}
    qid = {k: (e.get("external_ids") or {}).get("wikidata") for k, e in orgs.items()}
    wd = wikidata_leis({x for x in qid.values() if x})
    found: Dict[str, Outcome] = {}
    review, decided, none = [], [], []
    for eid, e in orgs.items():
        r = reviews.get(eid, {})
        if r.get("none"):
            decided.append(f"{eid}: none: {r['none']}")
            continue
        if r.get("confirmed"):
            decided.append(f"{eid}: confirmed {r['confirmed']}")
            continue
        cik = (e.get("external_ids") or {}).get("sec_cik")
        # No QID: no Wikidata LEI. A QID whose claims are not cached: unknown (None).
        o = choose(e, wd.get(qid[eid]) if qid[eid] else [],
                   sec_record(cik) if cik else None, set((r.get("rejected") or {}).keys()))
        found[eid] = o
        if o.review:
            review.append((eid, o))
        elif not o.lei:
            none.append(eid + (f" ({'; '.join(o.gaps)})" if o.gaps else ""))

    final, comments = {}, {}
    for eid in sorted(set(orgs) | set(old) | set(reviews)):
        r = reviews.get(eid, {})
        o = found.get(eid) or Outcome()
        pick = rc.decide(eid, old.get(eid), o.lei, r)
        if not pick:
            continue
        final[eid] = pick
        rec = record(pick)
        lab = rec.label() if rec else pick
        if r.get("confirmed") == pick:
            comments[eid] = [f"confirmed in reconcile_review.gleif: {lab}"]
        elif o.lei == pick:
            comments[eid] = [o.why]
        else:
            comments[eid] = [f"kept from the previous {IDS_FILE}: {lab}"]
            if o.lei:
                review.append((eid, Outcome(review=f"kept {pick}, but the sweep now finds {o.lei}",
                                            candidates=[x for x in [record(o.lei)] if x])))
    rels = relationships(final)
    when = (datetime.fromtimestamp(max(_read_mtimes), timezone.utc) if OFFLINE[0] and _read_mtimes
            else datetime.now(timezone.utc))
    return Sweep(sorted(orgs), final, comments, review, decided, none, rels, when.strftime("%Y-%m-%d"))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", type=Path, help="dry run: write the outputs here instead of the repo")
    ap.add_argument("--offline", action="store_true", help="use only the shared cache (gleif/); no network")
    args = ap.parse_args()
    OFFLINE[0] = args.offline

    ents = cue_export("entities")
    reviews = rc.load_review(SOURCE)
    old = rc.accepted_ids(ents, FIELD)
    res = sweep(ents, reviews, old)
    src = "Source: SRC-027 GLEIF (https://www.gleif.org), LEI data CC0."
    ids_header = [
        "GENERATED by scripts/gleif_sweep.py; do not edit by hand.",
        src + " Routes: Wikidata P1278 and the SEC CIK's EDGAR name; name-only matches go to review.",
        f"Retrieved {res.stamp}. LEIs on Organization entities only; review list in docs/sources/gleif-review.tsv.",
        "Review decisions live in reconcile_review.cue (reconcile_review.gleif) and are copied here as comments.",
    ]
    text = rc.render_overlay(FIELD, ids_header, res.final, reviews,
                             set(res.org_ids) | set(res.final), res.comments)
    docs_header = [
        "GENERATED by scripts/gleif_sweep.py; do not edit by hand.",
        src + " GLEIF Level 2 direct/ultimate parent records",
        f"between two entities with LEIs in {IDS_FILE}. Retrieved {res.stamp}. Identifiers and relationship facts only.",
    ]
    foreign = _docs.owned_elsewhere(DOCS_FILE)
    docs_text = render_documents(docs_header, res.rels, ents, foreign, own_connections())

    print(f"## written ({len(res.final)})")
    for eid in sorted(res.final):
        print(f"- {eid}: {res.final[eid]}: {res.comments[eid][0]}")
    print(f"\n## relationships between entities ({len(res.rels)})")
    for did, d in sorted(res.rels.items()):
        print(f"- {did}: {d['child']} -> {d['parent']} ({' and '.join(d['kinds'])})")
    print(f"\n## decided in reconcile_review.{SOURCE} ({len(res.decided)})")
    for row in res.decided:
        print(f"- {row}")
    print(f"\n## review list ({len(res.review)})")
    for eid, o in res.review:
        print(f"- {eid}: {o.review}: " + "; ".join(r.label() for r in o.candidates[:6]))
    print(f"\n## no LEI found ({len(res.none)})")
    for row in res.none:
        print(f"- {row}")
    if _misses:
        print(f"\nwarning: {len(_misses)} responses not cached", file=sys.stderr)
    try:
        path = rc.write_outputs(REPO / IDS_FILE, text, old=old, new=res.final, reviews=reviews,
                                out_dir=args.out_dir)
    except rc.ReviewGuardError as err:
        print(f"\nERROR: {err}", file=sys.stderr)
        return 2
    base = args.out_dir or REPO
    (base / DOCS_FILE).write_text(docs_text)
    tsv = (args.out_dir / REVIEW_TSV.name) if args.out_dir else REPO / REVIEW_TSV
    tsv.write_text(render_review(res.review))
    print(f"\nwrote {path} ({len(res.final)} LEIs), {base / DOCS_FILE} ({len(res.rels)} documents), "
          f"{tsv} ({len(res.review)} rows)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
