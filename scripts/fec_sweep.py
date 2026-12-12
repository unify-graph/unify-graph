#!/usr/bin/env python3
"""FEC individual contributions sweep (SRC-026, ticket 77).

Reads the FEC bulk "contributions by individuals" files (indivYY.zip) plus the
committee (cmYY.zip) and candidate (cnYY.zip) masters for each two-year cycle,
matches contributors to Person entities conservatively, and writes:

  fec_documents.cue  one #Document (doc_type "financial_record") per
                     entity x election cycle, cited as
                     "financial_record" evidence on the person; where a
                     recipient is the principal or authorised committee of a
                     candidate who is already an entity, a connection_details
                     entry that carries the document as evidence
  fec_ids.cue        external_ids.fec_candidate on Politician entities: an
                     exact-name match in the candidate master that is also the
                     entity's Wikidata P1839 value (namesakes run for office),
                     or the IDs recorded by hand in fec_review.cue
                     (candidate_ids), which always win; a list when there
                     are several
  docs/sources/fec-review.tsv
                     what was not accepted: entity id, cycles, row counts and a
                     reason. No address, city, employer or occupation.

Which persons are swept (first pass, kept small): Person entities typed
FinancialEnabler, Politician, GovernmentOfficial, Prosecutor, LegalProtection
or CoreNetwork, minus those whose Wikidata citizenship (scripts/
wikidata_enriched.json) is known and does not include the United States
(foreign nationals may not contribute to US federal elections).

Name rule: FEC NAME is "LAST, FIRST MIDDLE SUFFIX". It is reordered and
normalised with _match.normalize; a row matches an entity name or alias when
first name and surname are equal, generational suffixes (Jr, Sr, II, III, IV)
are equal, and middle names agree: a middle name or initial on one side only
is ignored, on both sides the initials must agree. Nicknames are not expanded
(aliases only).

Corroboration (needed to auto-accept): the row's EMPLOYER or OCCUPATION holds
a distinctive word from the entity's employers, taken only from the graph:
capitalised words of the entity's role and its Wikidata employers (P108, in
wikidata_enriched.json). Organisations merely connected to a person are not
used (a connection is not employment). Generic words (capital, group, bank,
university, ...), place names (US states and large cities: "STATE OF
ARKANSAS" says where, not who) and tokens of any Person entity's name, the
person's own included, never count. City
never corroborates on its own (too many entities share New York or Palm
Beach), and RETIRED / SELF-EMPLOYED / INFORMATION REQUESTED / blank employers
corroborate nothing.

Middle initial (needed to auto-accept): the name rule above ignores a middle
initial that only the row has, so a corroborated row is accepted only when its
middle initial, if any, agrees with the person's. The person's initial is the
one documented in the entity name or an alias; when none is, it is the most
common initial among that entity's corroborated rows (on a tie there is none,
and every corroborated row with an initial goes to review). Honorifics and
titles in the middle slot (MR, HON, THE HONORABLE, PROFESSOR) are not initials.
This check only removes rows from the accepted set.

Corroborated rows that pass the initial check are accepted; every other
name-matched row stays out of the graph and is counted in the review list.

Maintainer review (fec_review.cue, HAND-CURATED, read and never written
here): decisions on held-back rows are recorded per row group, the unit that
--inspect prints: name as filed, employer, occupation and state. A group is
named by group_key(), a 16-hex sha256 prefix of those four fields, so the
tracked file holds no employer, occupation or place. fec_review.accept groups
are accepted as they stand (a person checked the exact name as filed, so the
middle-initial rule does not apply to them); fec_review.reject groups never
enter the graph and are listed in the review file as rejected. Every other
row follows the rules above. A recorded key that matches no current group, or
whose row count changed, is reported on stderr and in the review list; the
decision is not applied to anything else. fec_review.candidate_ids holds
candidate IDs checked by hand against the candidate master: they are written
to fec_ids.cue as recorded, whatever Wikidata says, so a rerun keeps them.

Rows: individuals only (ENTITY_TP IND, or blank in older cycles). Refunds
(negative amounts) are summed in.

Duplicates, removed before matching rows are accepted or aggregated:
  - SUB_ID: one row per FEC record ID.
  - Memo rows (MEMO_CD X) are skipped: they restate a receipt reported
    elsewhere (for example a conduit's memo entry for an earmark).
  - Amendments: rows to one committee with the same date and amount from more
    than one FEC filing (FILE_NUM) are versions of one report; only the rows
    of the latest filing are kept. Rows within one filing are all kept (a
    primary and a general contribution made the same day are two rows). Rows
    without a FILE_NUM (older cycles) cannot be told apart this way and are
    all kept.
  - Conduits (ActBlue, WinRed and the like): an earmarked contribution
    appears as the conduit's pass-through row (type 24T, or an "earmarked
    for" note with the final recipient in OTHER_ID) and as the final
    recipient's receipt. It is counted once, at the final recipient: the
    conduit row is dropped when the recipient's row (same amount, within 31
    days) is present, and otherwise moved to the recipient.

Published per document: the cycle, first and last transaction date, total
amount, contribution count, the top recipients (committee name, ID and amount;
up to 10, then an "other committees" total), FEC filing IDs
(FILE_NUM) and FEC record IDs (SUB_ID, which older cycles need because their
FILE_NUM is blank). Never the contributor's street, city, state, ZIP, employer or
occupation, and never a link to the filing image (it shows the address).
scripts/check_site_data.py enforces this on site/data.

Downloads (untrusted data) live in the shared cache (_cache.cache_dir("fec")):
<cycle>/indivYY.zip etc., a meta.json with each file's sha256 and
Last-Modified, and the surname-prefiltered rows (hits-<hash>.txt), so a re-run
never rescans a zip whose pattern set is unchanged. `--offline` uses only the
cache.

Usage:
  python3 -I scripts/fec_sweep.py [--cycles 1990-2020] [--offline] [--dry-run]
  python3 -I scripts/fec_sweep.py --offline --inspect ENTITY   (review aid, stdout only)
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # -I drops the script dir
import _cache  # noqa: E402
import check_site_data  # noqa: E402
import enrichment_allowlist as allowlist  # noqa: E402
import _docs  # noqa: E402
import _match  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
BULK = "https://www.fec.gov/files/bulk-downloads/{cycle}/{kind}{yy}.zip"
UA = "Mozilla/5.0 (X11; Linux x86_64) research-client/1.0"
DOCS_OUT = "fec_documents.cue"
IDS_OUT = "fec_ids.cue"
REVIEW_OUT = REPO / "docs" / "sources" / "fec-review.tsv"
REVIEW_IN = "fec_review.cue"   # HAND-CURATED maintainer decisions, read only
SOURCE = "FEC bulk data: contributions by individuals"
DEFAULT_CYCLES = "1990-2020"

TARGET_TYPES = {"FinancialEnabler", "Politician", "GovernmentOfficial", "Prosecutor",
                "LegalProtection", "CoreNetwork"}

INDIV = ["CMTE_ID", "AMNDT_IND", "RPT_TP", "TRANSACTION_PGI", "IMAGE_NUM", "TRANSACTION_TP",
         "ENTITY_TP", "NAME", "CITY", "STATE", "ZIP_CODE", "EMPLOYER", "OCCUPATION",
         "TRANSACTION_DT", "TRANSACTION_AMT", "OTHER_ID", "TRAN_ID", "FILE_NUM", "MEMO_CD",
         "MEMO_TEXT", "SUB_ID"]
CM = ["CMTE_ID", "CMTE_NM", "TRES_NM", "CMTE_ST1", "CMTE_ST2", "CMTE_CITY", "CMTE_ST",
      "CMTE_ZIP", "CMTE_DSGN", "CMTE_TP", "CMTE_PTY_AFFILIATION", "CMTE_FILING_FREQ",
      "ORG_TP", "CONNECTED_ORG_NM", "CAND_ID"]
CN = ["CAND_ID", "CAND_NAME", "CAND_PTY_AFFILIATION", "CAND_ELECTION_YR", "CAND_OFFICE_ST",
      "CAND_OFFICE", "CAND_OFFICE_DISTRICT", "CAND_ICI", "CAND_STATUS", "CAND_PCC",
      "CAND_ST1", "CAND_ST2", "CAND_CITY", "CAND_ST", "CAND_ZIP"]

SUFFIXES = {"jr", "sr", "ii", "iii", "iv"}
PARTICLES = {"de", "la", "del", "della", "van", "von", "der", "den", "bin", "al", "da", "di", "le", "du"}
NO_EMPLOYER = {"", "retired", "self", "self employed", "selfemployed", "none", "n a", "na",
               "not employed", "unemployed", "information requested",
               "information requested per best efforts", "requested", "homemaker",
               "best efforts", "refused"}
GENERIC = set("""
the and of for inc llc ltd lp llp co corp corporation company companies group holdings holding
capital management partners partner global international foundation trust trusts fund funds
bank banking financial finance securities investments investment investor investors associates
advisors advisers advisory services service school university college institute center centre
new york american america national united states us usa office law firm firms former president
ceo chairman founder cofounder co executive senior chief director secretary attorney general
white house district court state family asset assets enterprises industries media news real
estate hotel hotels brands project projects club society system systems network networks lab
laboratory department dept federal government agency board council committee commission city
county york business businessman businesswoman consultant consulting self employed retired
north south east west first one world new times post press health care private public sector
partnership limited llc trustee trustees counsel lawyer legal defense defence victim victims
named alleged allegations associate known central node convicted documents documented former
current head deputy assistant special general's who whose through with from about over into
organization organisation credit florida foreign relations senate leader majority governor
intelligence justice commerce technologies technology ventures island southern secret sex
trafficker node convicted point towers olympics committee games report
era tech nations arranged scheduler apr junk daily interest research campaign presidential navy
properties european
""".split())
# Place names: an employer such as "STATE OF ARKANSAS" says where, not who (like CITY).
PLACES = set("""
alabama alaska arizona arkansas california colorado connecticut delaware georgia hawaii idaho
illinois indiana iowa kansas kentucky louisiana maine maryland massachusetts michigan minnesota
mississippi missouri montana nebraska nevada hampshire jersey mexico carolina dakota ohio oklahoma
oregon pennsylvania rhode island tennessee texas utah vermont virginia washington wisconsin wyoming
boston chicago houston austin richmond dallas miami palm beach angeles francisco oxford cambridge
london paris manhattan brooklyn columbus
""".split())


# ── names ────────────────────────────────────────────────────────

def _split_suffix(tokens):
    suf = {t for t in tokens if t in SUFFIXES}
    return [t for t in tokens if t not in SUFFIXES], suf


def parse_fec_name(raw: str):
    """'BLACK, LEON D. JR' -> (first, middles, surname, suffixes) or None."""
    if "," not in raw:
        return None
    last, _, given = raw.partition(",")
    lt, ls = _split_suffix(_match.normalize(last).split())
    gt, gs = _split_suffix(_match.normalize(given).split())
    while gt and gt[0] in _match.HONORIFICS:
        gt = gt[1:]
    if not lt or not gt:
        return None
    return gt[0], tuple(gt[1:]), " ".join(lt), frozenset(ls | gs)


def parse_entity_name(name: str):
    """'Steven A. Cohen' -> ('steven', ('a',), 'cohen', frozenset())."""
    toks, suf = _split_suffix(_match.normalize(name).split())
    if len(toks) < 2:
        return None
    i = len(toks) - 1
    while i > 1 and toks[i - 1] in PARTICLES:
        i -= 1
    return toks[0], tuple(toks[1:i]), " ".join(toks[i:]), frozenset(suf)


def names_match(a, b) -> bool:
    if a is None or b is None:
        return False
    if a[0] != b[0] or a[2] != b[2] or a[3] != b[3]:
        return False
    return all(x[0] == y[0] for x, y in zip(a[1], b[1]))


# Tokens that can stand in the middle-name slot without being a name.
NOT_MIDDLE = _match.HONORIFICS | {"professor", "the"}


def row_initial(parsed):
    """First letter of the first real middle name ("W MR" -> "w"; "MR" -> None)."""
    if parsed is None:
        return None
    return next((t[0] for t in parsed[1] if t not in NOT_MIDDLE), None)


def allowed_initials(entity_names, good):
    """(initials a corroborated row may carry, where they come from).

    The person's documented middle initials (entity name and aliases); if none
    is documented, the most common initial among the corroborated rows; on a
    tie, none (every row with an initial goes to review)."""
    documented = {row_initial(p) for p in entity_names} - {None}
    if documented:
        return documented, "documented one"
    counts = defaultdict(int)
    for r in good:
        i = row_initial(parse_fec_name(r["NAME"]))
        if i:
            counts[i] += 1
    if not counts:
        return set(), "most common one among corroborated rows"
    top = max(counts.values())
    best = [i for i, n in counts.items() if n == top]
    return (set(best) if len(best) == 1 else set()), "most common one among corroborated rows"


# ── corroboration ────────────────────────────────────────────────

def _words(text: str):
    return [t for t in _match.normalize(text).split() if len(t) >= 3]


def corroborators(eid, ent, wikidata, person_tokens):
    """Distinctive lowercase words that identify the person's employers: the
    entity's role and its Wikidata employers (P108). Generic words and every
    token of any Person entity's name (the person's own included: "Epstein"
    or "Trump" in an employer name is not proof of identity) never count."""
    banned = GENERIC | PLACES | person_tokens
    words = set()
    for n in (wikidata.get(eid, {}).get("properties", {}).get("employer") or []):
        words |= set(_words(n))
    for w in re.findall(r"\b[A-Z][A-Za-z0-9.&'-]+", ent.get("role") or ""):
        words |= set(_words(w))
    return {w for w in words if w not in banned and not w.isdigit() and not re.fullmatch(r"q\d+", w)}


def employer_hit(row, words):
    """Corroborating words found in EMPLOYER/OCCUPATION (frozenset, maybe empty)."""
    out = set()
    for field in ("EMPLOYER", "OCCUPATION"):
        norm = _match.normalize(row[field])
        if norm in NO_EMPLOYER:
            continue
        toks = set(norm.split())
        squashed = norm.replace(" ", "")
        for w in words:
            if w in toks or (len(w) >= 6 and w in squashed):
                out.add(w)
    return frozenset(out)


# ── downloads (shared cache) ─────────────────────────────────────

def cycle_dir(cycle: int) -> Path:
    d = _cache.cache_dir("fec") / str(cycle)
    d.mkdir(parents=True, exist_ok=True)
    return d


def _meta(d: Path) -> dict:
    p = d / "meta.json"
    return json.loads(p.read_text()) if p.exists() else {}


def fetch(cycle: int, kind: str, offline: bool):
    """The cached zip for kind (indiv/cm/cn), downloading it if missing."""
    d = cycle_dir(cycle)
    name = f"{kind}{str(cycle)[2:]}.zip"
    path = d / name
    if path.exists():
        return path
    if offline:
        print(f"fec: {cycle} {name} not cached (offline); skipped", file=sys.stderr)
        return None
    url = BULK.format(cycle=cycle, kind=kind, yy=str(cycle)[2:])
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    h = hashlib.sha256()
    part = path.with_suffix(".zip.part")
    try:
        with urllib.request.urlopen(req, timeout=120) as r, open(part, "wb") as f:
            modified = r.headers.get("Last-Modified", "")
            while chunk := r.read(1 << 20):
                h.update(chunk)
                f.write(chunk)
    except Exception as e:  # noqa: BLE001 — report and skip the cycle
        part.unlink(missing_ok=True)
        print(f"fec: {cycle} {name}: download failed ({type(e).__name__}); skipped", file=sys.stderr)
        return None
    part.rename(path)
    meta = _meta(d)
    meta[name] = {"sha256": h.hexdigest(), "last_modified": modified,
                  "retrieved": datetime.now(timezone.utc).strftime("%Y-%m-%d")}
    (d / "meta.json").write_text(json.dumps(meta, indent=1, sort_keys=True))
    print(f"fec: {cycle} {name} downloaded ({path.stat().st_size // (1 << 20)} MB)", file=sys.stderr)
    return path


def read_master(path: Path, cols):
    """{first column: row dict} of a small pipe-delimited master file."""
    out = {}
    with zipfile.ZipFile(path) as z:
        member = [n for n in z.namelist() if n.endswith(".txt")][0]
        with z.open(member) as f:
            for line in f:
                parts = line.decode("latin-1").rstrip("\r\n").split("|")
                if len(parts) >= len(cols):
                    out[parts[0]] = dict(zip(cols, parts))
    return out


def prefiltered(cycle: int, zpath: Path, surnames):
    """Rows of itcont.txt whose NAME starts with a target surname (cached)."""
    # Older cycles leave ENTITY_TP blank, so the pattern anchors on the field
    # separator only; the parser then checks that the hit is in NAME.
    pats = sorted(f"|{s.upper()}," for s in surnames) + sorted(f"|{s.upper()} " for s in surnames)
    key = hashlib.sha256(("\n".join(pats) + zpath.name + str(zpath.stat().st_size)).encode()).hexdigest()[:16]
    d = zpath.parent
    hits = d / f"hits-{key}.txt"
    if not hits.exists():
        for old in d.glob("hits-*.txt"):
            old.unlink()
        patfile = d / f"patterns-{key}.txt"
        patfile.write_text("\n".join(pats) + "\n")
        with zipfile.ZipFile(zpath) as z:
            member = max(z.infolist(), key=lambda i: i.file_size).filename
        tmp = hits.with_suffix(".part")
        with open(tmp, "wb") as out:
            unz = subprocess.Popen(["unzip", "-p", str(zpath), member], stdout=subprocess.PIPE)
            grep = subprocess.run(["grep", "-a", "-i", "-F", "-f", str(patfile)],
                                  stdin=unz.stdout, stdout=out, env={"LC_ALL": "C", "PATH": "/usr/bin:/bin"})
            unz.stdout.close()
            unz.wait()
        if unz.returncode != 0 or grep.returncode not in (0, 1):
            tmp.unlink(missing_ok=True)
            raise SystemExit(f"fec: {cycle}: scanning {zpath.name} failed")
        tmp.rename(hits)
        patfile.unlink()
        print(f"fec: {cycle} scanned {zpath.name}", file=sys.stderr)
    for line in hits.read_bytes().decode("latin-1").splitlines():
        parts = line.split("|")
        if len(parts) == len(INDIV):
            yield dict(zip(INDIV, parts))


# ── sweep ────────────────────────────────────────────────────────

def fec_date(s: str):
    """MMDDYYYY -> YYYY-MM-DD, or None."""
    if re.fullmatch(r"\d{8}", s or ""):
        return f"{s[4:]}-{s[:2]}-{s[2:4]}"
    return None


def parse_cycles(spec: str):
    lo, _, hi = spec.partition("-")
    lo, hi = int(lo), int(hi or lo)
    return [c for c in range(lo, hi + 1) if c % 2 == 0]


def _export_without_own_overlays(expr):
    files = sorted(p.name for p in REPO.glob("*.cue") if p.name not in (DOCS_OUT, IDS_OUT))
    out = subprocess.run(_match._cue_cmd() + ["export", *files, "-e", expr], cwd=REPO,
                         check=True, capture_output=True, text=True)
    return json.loads(out.stdout)


def entities_without_own_overlays():
    """Entities from every root .cue except this script's overlays, so the
    existing connection_details are known without our own additions."""
    return _export_without_own_overlays("entities")


def load_review():
    """fec_review from fec_review.cue: {"accept": {eid: {key: group}},
    "reject": {...}, "candidate_ids": {eid: {"ids": [...], ...}}}."""
    r = _export_without_own_overlays("fec_review")
    return {k: r.get(k) or {} for k in ("accept", "reject", "candidate_ids")}


def group_key(r) -> str:
    """Review key of a row's --inspect group (name as filed, employer,
    occupation, state): a sha256 prefix, so fec_review.cue names the group
    without holding any of those fields."""
    raw = "\t".join(r.get(k, "").upper() for k in ("NAME", "EMPLOYER", "OCCUPATION", "STATE"))
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()[:16]


def stale_review(review, rows):
    """Recorded groups that match no current row group, or whose row count
    changed: [(eid, key, recorded rows, current rows)]."""
    out = []
    for kind in ("accept", "reject"):
        for eid, groups in sorted((review.get(kind) or {}).items()):
            have = defaultdict(int)
            for r in rows.get(eid, {}).values():
                have[group_key(r)] += 1
            for key, g in sorted(groups.items()):
                if have.get(key, 0) != g["rows"]:
                    out.append((eid, key, g["rows"], have.get(key, 0)))
    return out


def targets(entities, wikidata):
    out = {}
    for eid, e in entities.items():
        types = set(e.get("@type") or {})
        if "Person" not in types or not (types & TARGET_TYPES):
            continue
        cit = wikidata.get(eid, {}).get("properties", {}).get("citizenship")
        if cit and "United States" not in cit:
            continue
        out[eid] = e
    return out


def sweep(cycles, offline):
    entities = entities_without_own_overlays()
    wikidata = json.loads((REPO / "scripts" / "wikidata_enriched.json").read_text())
    tgt = targets(entities, wikidata)
    person_tokens = {t for e in entities.values() if "Person" in (e.get("@type") or {})
                     for n in _match.entity_names(e) for t in _match.normalize(n).split()}
    names = {eid: [p for p in map(parse_entity_name, _match.entity_names(e)) if p]
             for eid, e in tgt.items()}
    words = {eid: corroborators(eid, e, wikidata, person_tokens) for eid, e in tgt.items()}
    surnames = {p[2] for ps in names.values() for p in ps}

    rows = defaultdict(dict)       # eid -> {sub_id: row (+cycle)}
    committees, candidates = {}, {}
    done_cycles = []
    for cycle in cycles:
        z = fetch(cycle, "indiv", offline)
        cm = fetch(cycle, "cm", offline)
        cn = fetch(cycle, "cn", offline)
        if not (z and cm and cn):
            continue
        done_cycles.append(cycle)
        committees[cycle] = read_master(cm, CM)
        candidates[cycle] = read_master(cn, CN)
        for row in prefiltered(cycle, z, surnames):
            if row["ENTITY_TP"] not in ("IND", "") or row["MEMO_CD"].strip().upper() == "X":
                continue
            fp = parse_fec_name(row["NAME"])
            for eid, ps in names.items():
                if any(names_match(fp, p) for p in ps):
                    row["cycle"] = cycle
                    rows[eid][row["SUB_ID"]] = row
    return tgt, entities, names, words, rows, committees, candidates, done_cycles


def _filenum(r):
    return int(r["FILE_NUM"]) if r["FILE_NUM"].strip().isdigit() else None


def _day(r):
    d = fec_date(r["TRANSACTION_DT"])
    return datetime.strptime(d, "%Y-%m-%d").toordinal() if d else None


def _amount(r):
    try:
        return round(float(r["TRANSACTION_AMT"] or 0), 2)
    except ValueError:
        return None


def is_conduit_row(r) -> bool:
    """A conduit's pass-through record (ActBlue, WinRed, ...): transaction
    type 24T, or an earmark note naming the final recipient in OTHER_ID."""
    if r["TRANSACTION_TP"].strip().upper() == "24T":
        return True
    return bool(r["OTHER_ID"].strip()) and "EARMARKED FOR" in r["MEMO_TEXT"].upper()


def dedupe(rs, stats):
    """One row per contribution (see the module docstring, "Duplicates").
    stats counts what each rule removed or moved."""
    # 1. Amended reports: rows to one committee with the same date and amount
    #    from more than one FEC filing are versions of one report; keep only
    #    the rows of the latest filing (highest FILE_NUM).
    groups = defaultdict(list)
    for r in rs:
        groups[(r["CMTE_ID"], r["TRANSACTION_DT"], r["TRANSACTION_AMT"])].append(r)
    kept = []
    for g in groups.values():
        files = {_filenum(r) for r in g} - {None}
        if len(files) > 1:
            latest = max(files)
            keep = [r for r in g if _filenum(r) in (latest, None)]
            stats["superseded by an amended filing"] += len(g) - len(keep)
            kept += keep
        else:
            kept += g
    # 2. Conduits: an earmarked contribution shows up as the conduit's
    #    pass-through row and as the final recipient's receipt. Count it once,
    #    at the final recipient: drop the conduit row when the recipient's row
    #    (same amount, within 31 days) is present, else move it to the recipient.
    conduit = [r for r in kept if is_conduit_row(r)]
    others = [r for r in kept if not is_conduit_row(r)]
    used = set()
    for c in conduit:
        target, amt, day = c["OTHER_ID"].strip(), _amount(c), _day(c)
        match = next((o for o in others if id(o) not in used and o["CMTE_ID"] == target
                      and _amount(o) == amt and day is not None and _day(o) is not None
                      and abs(_day(o) - day) <= 31), None)
        if match is not None:
            used.add(id(match))
            stats["conduit pass-through counted at the final recipient"] += 1
        elif target:
            others.append(dict(c, CMTE_ID=target, conduit=c["CMTE_ID"]))
            stats["conduit pass-through moved to the final recipient"] += 1
        else:
            others.append(c)
    return others


def _span(rs):
    cycles = sorted({r["cycle"] for r in rs})
    return f"{cycles[0]}-{cycles[-1]}" if len(cycles) > 1 else str(cycles[0])


def decide(tgt, words, rows, names, decisions=None):
    """{eid: accepted rows}, [review records].

    Rows in a group the maintainer accepted (decisions["accept"]) are
    accepted; rows in a rejected group are listed as rejected and go no
    further. Otherwise a row is accepted only when its employer or occupation
    corroborates and its middle initial, if it has one, agrees with the
    person's (see allowed_initials); every other name-matched row goes to
    review."""
    decisions = decisions or {}
    accepted, review = {}, []
    for eid in sorted(tgt):
        rs = list(rows.get(eid, {}).values())
        if not rs:
            continue
        acc_keys = set((decisions.get("accept") or {}).get(eid, {}))
        rej_keys = set((decisions.get("reject") or {}).get(eid, {}))
        by_hand = [r for r in rs if group_key(r) in acc_keys]
        rejected = [r for r in rs if group_key(r) in rej_keys and group_key(r) not in acc_keys]
        if by_hand:
            accepted[eid] = by_hand
        if rejected:
            review.append((eid, _span(rejected), len(rejected), 0,
                           "rejected in maintainer review (fec_review.cue): not this person; not written"))
        decided = {id(r) for r in by_hand + rejected}
        rs = [r for r in rs if id(r) not in decided]
        if not rs:
            continue
        hits = [(r, employer_hit(r, words[eid])) for r in rs]
        good = [r for r, h in hits if h]
        cycles = sorted({r["cycle"] for r in rs})
        span = f"{cycles[0]}-{cycles[-1]}" if len(cycles) > 1 else str(cycles[0])
        if not good:
            reason = ("no corroborating employer word known for the entity" if not words[eid]
                      else "name match only; employer/occupation does not corroborate")
            review.append((eid, span, len(rs), 0, reason))
            continue
        allowed, basis = allowed_initials(names.get(eid, []), good)
        keep = [r for r in good if row_initial(parse_fec_name(r["NAME"])) in allowed | {None}]
        moved = [r for r in good if r not in keep]
        if keep:
            accepted[eid] = accepted.get(eid, []) + keep
        if len(good) < len(rs):
            review.append((eid, span, len(rs) - len(good), 0,
                           "accepted rows written; these uncorroborated rows were not"))
        if moved:
            mc = sorted({r["cycle"] for r in moved})
            mspan = f"{mc[0]}-{mc[-1]}" if len(mc) > 1 else str(mc[0])
            review.append((eid, mspan, len(moved), len(moved),
                           f"employer corroborates, but the middle initial differs from the {basis}"))
    return accepted, review


WD_API = "https://www.wikidata.org/w/api.php"


def wikidata_fec_ids(qids, offline):
    """{QID: {FEC IDs}} from Wikidata P1839 (wbgetentities, 50 IDs a call),
    cached in the fec cache."""
    path = _cache.cache_dir("fec") / "wikidata-p1839.json"
    cached = json.loads(path.read_text()) if path.exists() else {}
    missing = sorted(set(qids) - set(cached))
    if missing and not offline:
        for k in range(0, len(missing), 50):
            url = WD_API + "?" + urllib.parse.urlencode({
                "action": "wbgetentities", "ids": "|".join(missing[k:k + 50]),
                "props": "claims", "format": "json"})
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=60) as r:
                data = json.load(r)
            for q, ent in data.get("entities", {}).items():
                cached[q] = sorted(c["mainsnak"]["datavalue"]["value"]
                                   for c in (ent.get("claims") or {}).get("P1839", [])
                                   if c.get("mainsnak", {}).get("datavalue"))
        path.write_text(json.dumps(cached, indent=1, sort_keys=True))
    return {q: set(cached.get(q, [])) for q in qids}


def candidate_ids(tgt, candidates, offline, hand=None):
    """({eid: [CAND_ID, ...]}, review records) for Politician
    entities. IDs recorded by hand (fec_review.candidate_ids) are used as they
    stand. Otherwise a name match in the candidate master is not enough
    (namesakes run for office), so an ID is written only when it is also the
    entity's single Wikidata P1839 value among the exact-name matches;
    everything else goes to review."""
    hand = hand or {}
    ids = {eid: list(d["ids"]) for eid, d in hand.items()}
    known = {cid for cyc in candidates.values() for cid in cyc}
    for eid, cids in ids.items():
        for cid in cids:
            if candidates and cid not in known:
                print(f"fec: warning: hand-recorded candidate ID {cid} ({eid}) is not in the "
                      "candidate master of any cycle swept", file=sys.stderr)
    found = defaultdict(set)
    pols = {eid: e for eid, e in tgt.items()
            if "Politician" in (e.get("@type") or {}) and eid not in hand}
    for eid, e in pols.items():
        ps = [p for p in map(parse_entity_name, _match.entity_names(e)) if p]
        for cyc in candidates.values():
            for cid, c in cyc.items():
                if any(names_match(parse_fec_name(c["CAND_NAME"]), p) for p in ps):
                    found[eid].add(cid)
    qids = {eid: (pols[eid].get("external_ids") or {}).get("wikidata") for eid in found}
    wd = wikidata_fec_ids({q for q in qids.values() if q}, offline) if any(qids.values()) else {}
    review = []
    for eid, s in sorted(found.items()):
        both = s & wd.get(qids[eid], set())
        if len(both) == 1:
            ids[eid] = sorted(both)
        elif not both:
            review.append((eid, "-", len(s), 0, "candidate ID overlay: name matches an FEC candidate but Wikidata P1839 does not confirm it"))
        else:
            review.append((eid, "-", len(both), 0, "candidate ID overlay: several confirmed FEC candidate IDs, one field"))
    return ids, review


def money(x: float) -> str:
    return f"-${-x:,.2f}" if x < 0 else f"${x:,.2f}"


def cue_str(s: str) -> str:
    return json.dumps(s, ensure_ascii=False)


TOP_RECIPIENTS = 10


def build(accepted, entities, committees, cand_ids):
    """documents {doc_id: body}, evidence {eid: {doc_id}}, details {(a, b): {doc_id}}.

    One document per person and election cycle: count, total, first and last
    date, the top recipients by amount (committee name, ID, amount; up to
    TOP_RECIPIENTS, then an "other committees" total) and every FEC filing ID
    and record ID, so each contribution stays traceable."""
    by_cand = {cid: eid for eid, cids in cand_ids.items() for cid in cids}
    groups = defaultdict(list)
    for eid, rs in accepted.items():
        for r in rs:
            groups[(eid, r["cycle"])].append(r)
    docs, evidence, details = {}, defaultdict(set), defaultdict(set)
    for (eid, cycle), rs in sorted(groups.items()):
        doc_id = f"FEC-{cycle}-{eid}"
        dates = sorted(d for d in (fec_date(r["TRANSACTION_DT"]) for r in rs) if d)
        total = sum(float(r["TRANSACTION_AMT"] or 0) for r in rs)
        per = defaultdict(float)
        for r in rs:
            per[r["CMTE_ID"]] += float(r["TRANSACTION_AMT"] or 0)
        ranked = sorted(per.items(), key=lambda kv: (-kv[1], kv[0]))

        def cname(cmte):
            return (committees.get(cycle, {}).get(cmte, {}).get("CMTE_NM") or "unknown committee").strip()
        top = "; ".join(f"{cname(c)} ({c}) {money(a)}" for c, a in ranked[:TOP_RECIPIENTS])
        rest = ranked[TOP_RECIPIENTS:]
        if rest:
            top += f"; other committees ({len(rest)}) {money(sum(a for _, a in rest))}"
        files = sorted({r["FILE_NUM"] for r in rs if r["FILE_NUM"].strip()},
                       key=lambda x: int(x) if x.isdigit() else 0)
        subs = sorted(r["SUB_ID"] for r in rs)
        span = (dates[0] if len(dates) == 1 else f"{dates[0]} to {dates[-1]}") if dates else "undated"
        desc = (f"FEC individual contributions, {cycle - 1}-{cycle} cycle: {len(rs)} "
                f"contribution{'s' if len(rs) != 1 else ''} totalling {money(total)} from "
                f"{entities[eid]['name']} to {len(per)} committee{'s' if len(per) != 1 else ''}, {span}. "
                f"Recipients: {top}. FEC filing IDs: {', '.join(files) or 'none listed'}; "
                f"FEC record IDs (SUB_ID): {', '.join(subs)}")
        body = {"description": desc, "doc_type": "financial_record", "source": SOURCE,
                "mentions": {eid: True}}
        if dates:
            body["date"] = dates[0]
            body["year"] = int(dates[0][:4])
        for cmte in per:
            c = committees.get(cycle, {}).get(cmte, {})
            cand = by_cand.get(c.get("CAND_ID", "")) if c.get("CMTE_DSGN") in ("P", "A") else None
            if cand and cand != eid:
                body["mentions"][cand] = True
                details[(eid, cand)].add(doc_id)
        docs[doc_id] = body
        evidence[eid].add(doc_id)
    return docs, evidence, details


def render_docs(docs, evidence, details, existing, foreign, meta_line):
    out = ["// GENERATED by scripts/fec_sweep.py; do not edit by hand.",
           "// Source: SRC-026 FEC bulk data, contributions by individuals (https://www.fec.gov/data/browse-data/?tab=bulk-data)",
           meta_line,
           "// One document per person x election cycle: count, total, dates, top recipients, filing and record IDs only.",
           "// Contributor addresses, cities, ZIP codes, employers and occupations are never written.",
           "package creeps", "", "documents: {"]
    for doc_id, body in sorted(docs.items()):
        body = _docs.stub_or_mentions(doc_id, body, foreign)
        out.append(f"\t{cue_str(doc_id)}: {{")
        for k in ("description", "doc_type", "source", "date", "year"):
            if k in body and k in allowlist.FEC_DOCUMENT:
                v = body[k]
                out.append(f"\t\t{k}: {v if isinstance(v, int) else cue_str(v)}")
        m = ", ".join(f"{k}: true" for k in sorted(body["mentions"]))
        out.append(f"\t\tmentions: {{{m}}}")
        out.append("\t}")
    out += ["}", "", "entities: {"]
    for eid in sorted(evidence):
        ev = ", ".join(f"{cue_str(d)}: \"financial_record\"" for d in sorted(evidence[eid]))
        out.append(f"\t{eid}: evidence: {{{ev}}}")
    for (a, b), ids in sorted(details.items()):
        ev = ", ".join(f"{cue_str(d)}: \"financial_record\"" for d in sorted(ids))
        fwd = (existing.get(a, {}).get("connection_details") or {}).get(b)
        rev = (existing.get(b, {}).get("connection_details") or {}).get(a)
        if rev is not None and fwd is None:
            # the pair is already described from the candidate's side: add evidence there
            out.append(f"\t{b}: connection_details: {a}: evidence: {{{ev}}}")
        elif fwd is None:
            out.append(f"\t{a}: connection_details: {b}: {{confidence: \"low\", rel_type: \"financial\", "
                       f"evidence: {{{ev}}}}}")
        else:  # existing pair: add evidence only, confidence and rel_type unchanged
            out.append(f"\t{a}: connection_details: {b}: evidence: {{{ev}}}")
    out += ["}", ""]
    return "\n".join(out)


def render_ids(cand_ids, meta_line, hand=None):
    hand = hand or {}
    out = ["// GENERATED by scripts/fec_sweep.py; do not edit by hand.",
           "// Source: SRC-026 FEC bulk data, candidate master (https://www.fec.gov/data/browse-data/?tab=bulk-data)",
           meta_line,
           "// FEC candidate IDs on Politician entities only: an exact-name match in the candidate master that Wikidata P1839 confirms,",
           "// or IDs recorded by hand in fec_review.cue (candidate_ids), copied as they stand with their source note.",
           "package creeps", "", "entities: {"]
    for eid, cids in sorted(cand_ids.items()):
        val = cue_str(cids[0]) if len(cids) == 1 else "[" + ", ".join(map(cue_str, cids)) + "]"
        if eid in hand:
            out.append(f"\t// {eid}: {hand[eid]['note']}")
        out.append(f"\t{eid}: external_ids: fec_candidate: {val}")
    out += ["}", ""]
    return "\n".join(out)


def leaks(docs, rows):
    """Privacy problems in the documents about to be written: the site-data
    check's FEC rules, plus any matched row's ZIP code, as a number of its own,
    in the text before the filing IDs (the digits inside a committee ID such as
    C00100225 are not a ZIP code)."""
    found = list(check_site_data.fec_problems(DOCS_OUT, {d: dict(b, doc_id=d) for d, b in docs.items()}))
    zips = {r["ZIP_CODE"].strip()[:5] for r in rows if len(r["ZIP_CODE"].strip()) >= 5}
    for d, b in docs.items():
        head = check_site_data.FEC_FILINGS.sub("", b["description"])
        if any(re.search(rf"\b{re.escape(z)}\b", head) for z in zips):
            found.append(f"{d}: a contributor ZIP code appears in the description")
    return found


def inspect(eid, words, rows, decisions=None):
    """Group one entity's matched rows by name, employer, occupation and state,
    with each group's review key (group_key) and recorded decision."""
    decisions = decisions or {}
    acc = (decisions.get("accept") or {}).get(eid, {})
    rej = (decisions.get("reject") or {}).get(eid, {})
    groups = defaultdict(lambda: [0, 0.0, set()])
    for r in rows.get(eid, {}).values():
        hit = employer_hit(r, words.get(eid, set()))
        g = groups[(group_key(r), r["NAME"].upper(), r["EMPLOYER"].upper(), r["OCCUPATION"].upper(),
                    r["STATE"], ",".join(sorted(hit)) or "-")]
        g[0] += 1
        g[1] += float(r["TRANSACTION_AMT"] or 0)
        g[2].add(r["cycle"])
    print(f"{eid}: corroborating words {sorted(words.get(eid, set()))}")
    print("key\treview\trows\ttotal\tcycles\tname\temployer\toccupation\tstate\tcorroborated by")
    for (key, name, emp, occ, st, hit), (n, tot, cyc) in sorted(groups.items(), key=lambda kv: (-kv[1][0], kv[0])):
        dec = "accept" if key in acc else "reject" if key in rej else "-"
        print(f"{key}\t{dec}\t{n}\t{money(tot)}\t{min(cyc)}-{max(cyc)}\t{name}\t{emp}\t{occ}\t{st}\t{hit}")


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cycles", default=DEFAULT_CYCLES, help="even years, e.g. 1990-2020")
    ap.add_argument("--offline", action="store_true", help="use only cached downloads")
    ap.add_argument("--dry-run", action="store_true", help="print counts, write nothing")
    ap.add_argument("--inspect", metavar="ENTITY",
                    help="print one entity's name-matched rows, grouped, to stdout (for review); "
                         "writes nothing. Output holds employers and states: never paste it into tracked files")
    a = ap.parse_args(argv)
    cycles = parse_cycles(a.cycles)
    tgt, entities, names, words, rows, committees, candidates, done = sweep(cycles, a.offline)
    stats = defaultdict(int)
    rows = {eid: {r["SUB_ID"]: r for r in dedupe(list(rs.values()), stats)} for eid, rs in rows.items()}
    decisions = load_review()
    accepted, review = decide(tgt, words, rows, names, decisions)
    if a.inspect:
        inspect(a.inspect, words, rows, decisions)
        return 0
    if a.cycles == DEFAULT_CYCLES:  # a partial sweep sees fewer rows per group
        for eid, key, want, got in stale_review(decisions, rows):
            print(f"fec: warning: fec_review.cue group {eid}/{key} recorded {want} rows, "
                  f"matches {got} now; not applied to other rows", file=sys.stderr)
            review.append((eid, "-", got, 0, f"maintainer review group {key} recorded {want} rows; "
                           "the data changed, review it again"))
    cand_ids, cand_review = candidate_ids(tgt, candidates, a.offline, decisions["candidate_ids"])
    review += cand_review
    docs, evidence, details = build(accepted, entities, committees, cand_ids)
    n_rows = sum(len(v) for v in accepted.values())
    print(f"fec: cycles swept {done[0] if done else '-'}-{done[-1] if done else '-'} ({len(done)}); "
          f"entities checked {len(tgt)}; with name matches {len(rows)}; auto-accepted "
          f"{len(accepted)} ({n_rows} rows, {len(docs)} documents, {len(details)} connection details); "
          f"to review {len({r[0] for r in review})}; candidate IDs {len(cand_ids)}")
    for k, v in sorted(stats.items()):
        print(f"fec: dedupe (all name-matched rows): {k}: {v}")
    if a.dry_run:
        for r in review:
            print("review", *r, sep="\t")
        return 0
    foreign = _docs.owned_elsewhere(DOCS_OUT)
    metas = {c: _meta(cycle_dir(c)) for c in done}
    newest = max((m.get("retrieved", "") for mm in metas.values() for m in mm.values()), default="")
    meta_line = (f"// Cycles {done[0]}-{done[-1]} (indiv/cm/cn zips; sha256 per file in the shared cache "
                 f"fec/<cycle>/meta.json); retrieved {newest or 'unknown'}.") if done else "// No cycles swept."
    text = render_docs(docs, evidence, details, entities, foreign, meta_line)
    bad = leaks(docs, [r for rs in accepted.values() for r in rs])
    if bad:
        for b in bad:
            print(f"fec: {b}", file=sys.stderr)
        raise SystemExit("fec: refusing to write: the output would leak contributor data")
    (REPO / DOCS_OUT).write_text(text)
    (REPO / IDS_OUT).write_text(render_ids(cand_ids, meta_line, decisions["candidate_ids"]))
    lines = ["# GENERATED by scripts/fec_sweep.py. FEC matches held back for human review (ticket 77).",
             "# Columns: entity id, cycles with name matches, rows, corroborated rows, reason.",
             "# Rows never include addresses, cities, employers or occupations.",
             "entity\tcycles\trows\tcorroborated\treason"]
    lines += ["\t".join(map(str, r)) for r in sorted(review)]
    REVIEW_OUT.write_text("\n".join(lines) + "\n")
    print(f"fec: wrote {DOCS_OUT}, {IDS_OUT}, {REVIEW_OUT.relative_to(REPO)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
