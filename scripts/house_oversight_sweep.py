#!/usr/bin/env python3
"""House Oversight sweep (SRC-005, ADR-008, ticket 19).

Registers each House Oversight transcript and the 2026-11-10 majority report
as a #Document, matches entity names + aliases against the PDF text to fill
`mentions`, and writes two CUE overlays (package creeps):

  house_oversight_documents.cue  #Document per Oversight item (doc_id
                                 HOC-<witness>-<yyyy-mm-dd>, or the Bates ID),
                                 plus stubs for the EFTA IDs the majority
                                 report cites that no other file registers
  house_oversight_evidence.cue   evidence citations: "testimonial" for
                                 transcripts, "documentary" for the report and
                                 for the EFTA documents it cites

Role (ADR-005/006): evidence only. This script never creates entities or
candidates. Names that are not in the graph, and fuzzy matches, are printed
for the ticket's Comments.

Matching (scripts/_match.py): exact normalised name/alias matches only go into
`mentions`. The PDF text is split into 1–4 token n-grams; fuzzy matching runs
only over capitalised n-grams that share a token with some entity name, and its
hits are reported, never written. Each transcript also mentions its witness
(the manifest maps it by hand), because a witness's own transcript often names
them in a form the matcher does not know ("WILLIAM H. GATES, III").

EFTA citations: each EFTA ID found in the report is attached to the entities
named (exact match) in its own citation (the ID through the parenthetical
description after it), not the whole footnote. EFTA IDs whose footnote names no
entity are registered without a citation and listed.

Downloads and extracted text are untrusted data. They live only in the
gitignored cache .cache/oversight/ (pdf/ and text/), are parsed as PDF/text
only, and nothing from them is committed except IDs, dates and entity keys.
pypdf is needed; run with the cache venv and -I:

  python3 -m venv .cache/venv && .cache/venv/bin/pip install pypdf
  .cache/venv/bin/python3 -I scripts/house_oversight_sweep.py [--offline] [--dry-run]

--offline skips sitemap discovery and downloads (uses the cached PDFs).

Estate load file (ticket 27): the rows of HOUSE_OVERSIGHT_009.csv listed in
KEEP become #Documents (doc_id = Bates Begin). Their Author, Email
From/To/CC/BCC, Email Subject/Title, Document Title and Original Filename are
matched (exact, via _match.py; "Last, First" flipped in the party columns;
Custodian ignored). Email parties get an "email" citation, authors a
"documentary" one; title-only matches go into `mentions` only. The CSV is
read on every run (KEEP is non-empty) from .cache/oversight/ and must match
the pinned sha256. --load-file PATH reads it from PATH instead and prints
every matched row, kept or dropped, for the human KEEP review. Nothing from
the CSV but Bates IDs, dates, extensions and entity keys is written.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
import subprocess
import sys
import urllib.request
from dataclasses import dataclass
from datetime import date
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPTS))  # -I drops the script dir; _match is ours
from _match import (Matcher, _cue_cmd, ends_name, fuzzable, is_person, load_entities,  # noqa: E402
                    normalize, split_possessive)
import _cache  # noqa: E402
from _docs import load_registry, owned_by, owned_elsewhere  # noqa: E402

REPO = SCRIPTS.parent
CACHE = _cache.cache_dir("oversight")
PDF_DIR = CACHE / "pdf"
TEXT_DIR = CACHE / "text"
DOCS_OUT = REPO / "house_oversight_documents.cue"
EVID_OUT = REPO / "house_oversight_evidence.cue"
UA = "Mozilla/5.0 (X11; Linux x86_64) unify-graph-oversight-sweep/1.0"
SOURCE = "House Oversight Committee"
EFTA_SOURCE = "DOJ EFTA via House Oversight majority report (2026-11-10)"
UP = "https://oversight.house.gov/wp-content/uploads/"
REPORT_RELEASE = ("https://oversight.house.gov/release/house-oversight-committee-releases-report-on-"
                  "the-federal-governments-mishandling-of-epstein-and-maxwell-criminal-investigations/")
SITEMAPS = [f"https://oversight.house.gov/release-sitemap{n}.xml" for n in ("", "2", "3", "4")]
DISCOVER_SINCE = "2026-04-25"
DISCOVER_RE = re.compile(r"epstein|maxwell|transcript|leon-black|deposition", re.I)

# Hand-curated manifest (research: docs/new-releases-2026-12-research.md and
# docs/epstein-primary-sources-2026-research.md). `date` is the interview or
# deposition date from the transcript's cover page (the report's citation for
# scanned transcripts); `entity` is the witness's graph entity, if any.
#   (slug, witness, kind, date, entity, url)
ITEMS = [
    ("waitt", "Ted Waitt", "interview", "2026-04-30", None, UP + "2026/05/Waitt-Transcript.pdf"),
    ("lutnick", "Howard Lutnick", "interview", "2026-05-06", "howard_lutnick", UP + "2026/05/Lutnick-Transcript.pdf"),
    ("noel", "Tova Noel", "interview", "2026-05-18", None, UP + "2026/06/Tova-Noel-Transcript.pdf"),
    ("kellen", "Sarah Kellen", "interview", "2026-05-21", "sarah_kellen",
     "https://drive.google.com/file/d/1nPDWYcqxugpod1-b98xuayS-RkUtrcyS/view"),
    ("bondi", "Pam Bondi", "interview", "2026-05-29", "pam_bondi", UP + "2026/06/Final-Bondi-Transcript.pdf"),
    ("groff", "Lesley Groff", "interview", "2026-06-09", "lesley_groff", UP + "2026/06/Lesley-Groff-Transcript.pdf"),
    ("gates", "Bill Gates", "interview", "2026-06-10", "bill_gates", UP + "2026/06/Bill-Gates-Transcript.pdf"),
    ("black", "Leon Black", "interview", "2026-06-26", "leon_black", UP + "2026/07/Leon-Black-Final-Transcript-7.16.26.pdf"),
    ("band", "Doug Band", "interview", "2026-06-30", None, UP + "2026/07/Band-Final-Transcript-7.16.26.pdf"),
    ("ruemmler", "Kathryn Ruemmler", "interview", "2026-07-15", "kathryn_ruemmler",
     UP + "2026/07/Ruemmler-Final-Transcript_Redact-7.28.26.pdf"),
    ("staley", "Jes Staley", "interview", "2026-07-24", "jes_staley",
     UP + "2026/08/Jes-Staley-Final-Transcript_Redacted-8.26.26.pdf"),
    ("black", "Leon Black", "nonappearance", "2026-09-03", "leon_black", UP + "2026/11/Black-Empty-Chair-Final-Transcript.pdf"),
    ("maxwell", "Ghislaine Maxwell", "deposition", "2026-02-09", "maxwell", UP + "2026/11/Maxwell-Final-Transcript.pdf"),
    ("wexner", "Les Wexner", "deposition", "2026-02-18", "wexner", UP + "2026/11/Wexner-Final-Transcript.pdf"),
    ("hillary-clinton", "Hillary Clinton", "deposition", "2026-02-26", None, UP + "2026/11/HRC-Final-Transcript.pdf"),
    ("bill-clinton", "Bill Clinton", "deposition", "2026-02-27", "bill_clinton", UP + "2026/11/WJC-Final-Transcript.pdf"),
    ("kahn", "Richard Kahn", "deposition", "2026-03-11", "richard_kahn", UP + "2026/11/Kahn-Final-Transcript.pdf"),
    ("indyke", "Darren Indyke", "deposition", "2026-03-19", "darren_indyke", UP + "2026/11/Indyke-Final-Transcript.pdf"),
    ("barr", "William Barr", "deposition", "2025-08-18", "bill_barr", UP + "2025/09/Barr-Transcript.pdf"),
    ("acosta", "Alexander Acosta", "interview", "2025-09-19", "acosta",
     "https://www.dropbox.com/scl/fi/amc04yr68a1z3ei7hyam3/Acosta-Transcript.pdf?rlkey=cos17ny9t456dugkht352gqju&dl=0"),
    ("majority-report", None, "report", "2026-11-10", None,
     UP + "2026/11/A-Review-of-the-Federal-Governments-Mishandling-of-the-Jeffrey-Epstein-and-"
     "Ghislaine-Maxwell-Criminal-Investigations_OGR-Maj-Report.pdf"),
]

# Direct-download forms for the two items not hosted on oversight.house.gov.
DOWNLOAD = {
    "kellen": "https://drive.google.com/uc?export=download&id=1nPDWYcqxugpod1-b98xuayS-RkUtrcyS",
    "acosta": ("https://www.dropbox.com/scl/fi/amc04yr68a1z3ei7hyam3/Acosta-Transcript.pdf"
               "?rlkey=cos17ny9t456dugkht352gqju&dl=1"),
}

# Bates-numbered estate pages the report reproduces (2025-09-08 estate batch).
BATES = {
    "HOUSE_OVERSIGHT_000400": {
        "bates_range": "HOUSE_OVERSIGHT_000400-HOUSE_OVERSIGHT_000401",
        "description": "Epstein estate production pages (address book) reproduced in the 2026-11-10 majority report",
        "source": "House Oversight Committee, Epstein estate records (2025-09-08)",
        "date": "2025-09-08",
        "mentions": ["epstein"],
    },
}

# Estate load file (ticket 27). Source of record: a third-party gist that
# reproduces volume 009's load file, pinned by sha256 (decided 2026-12-09; the
# official Drive copy was not compared). Values are what the GitHub gist API
# returned on 2026-12-09: `revision` is the gist's only history version,
# `raw_url` holds the file's blob ID.
LOAD_FILE = {
    "name": "HOUSE_OVERSIGHT_009.csv",
    "gist": "https://gist.github.com/segyges/aff315da48c09c779f6a754a3b18c57b",
    "revision": "b7ec2e8356ca2ca11a3f766a7ea74ad8ebe4801b",
    "gist_created": "2025-11-13",
    "raw_url": ("https://gist.githubusercontent.com/segyges/aff315da48c09c779f6a754a3b18c57b/raw/"
                "34a3b70ea23e87740403dee95d0de778c9f5d982/HOUSE_OVERSIGHT_009.csv"),
    "sha256": "001bf8d91b8e571f15f203a2005faedb8efddc7c3e23cbc0086ba6228b9d4f64",
}
LOAD_FILE_CACHE = CACHE / LOAD_FILE["name"]

# Load-file rows registered as documents: a human keeps each one (ticket 27).
# Run with --load-file to print every matched row. Rows naming only Epstein
# (the custodian of every row), template titles and news clippings are left out.
# PROPOSED by the agent on 2026-12-09; the human confirms before merge.
KEEP = {
    "HOUSE_OVERSIGHT_010715": "a newsletter by Peggy Siegal (filename names her; mentions only)",
    "HOUSE_OVERSIGHT_012103": "a court filing concerning Virginia Giuffre (mentions only)",
    "HOUSE_OVERSIGHT_015650": "a filing in civil litigation naming Alan Dershowitz (mentions only)",
    "HOUSE_OVERSIGHT_019849": "a later newsletter by Peggy Siegal, draft copy (mentions only)",
    "HOUSE_OVERSIGHT_019864": "the same newsletter by Peggy Siegal, final copy (mentions only)",
    "HOUSE_OVERSIGHT_023120": "a document authored by Lawrence Krauss",
    "HOUSE_OVERSIGHT_023121": "a document authored by Lawrence Krauss",
    "HOUSE_OVERSIGHT_023123": "a document authored by Lawrence Krauss",
    "HOUSE_OVERSIGHT_024271": "a company presentation by Blockchain Capital (mentions only)",
    "HOUSE_OVERSIGHT_025797": "a document authored by Tom Pritzker",
    "HOUSE_OVERSIGHT_026854": "a document authored by Darren Indyke",
    "HOUSE_OVERSIGHT_031533": "a document authored by Ken Starr",
}

EFTA_RE = re.compile(r"EFTA\d{8}")
FOOTNOTE_START = re.compile(r"^\s*\d{1,3} [A-Z“\"]")
CAP_RUN = re.compile(r"(?:[A-Z][A-Za-z'’\-]+|[A-Z]\.)(?:[ \t]+(?:[A-Z][A-Za-z'’\-]+|[A-Z]\.))+")


def doc_id(slug, d):
    return f"HOC-{slug}-{d}"


def description(witness, kind, d):
    if kind == "report":
        return ("House Oversight majority staff report: A Review of the Federal Government's "
                "Mishandling of the Epstein and Maxwell Criminal Investigations")
    if kind == "nonappearance":
        return f"House Oversight deposition record: {witness} did not appear ({d})"
    word = "deposition" if kind == "deposition" else "transcribed interview"
    return f"House Oversight {word} of {witness} ({d})"


# ── fetching ─────────────────────────────────────────────────────

def fetch(url, timeout=120):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        if r.status != 200:
            raise RuntimeError(f"{url}: HTTP {r.status}")
        return r.read()


def discover():
    """Flag Epstein-related releases and report-page PDFs not in the manifest."""
    known = {u for *_, u in ITEMS}
    new = []
    for sm in SITEMAPS:
        xml = fetch(sm).decode("utf-8", "replace")
        for loc, lm in re.findall(r"<loc>([^<]+)</loc>\s*<lastmod>([^<]+)</lastmod>", xml):
            if lm >= DISCOVER_SINCE and DISCOVER_RE.search(loc):
                new.append(("release", lm[:10], loc))
    page = fetch(REPORT_RELEASE).decode("utf-8", "replace")
    for u in sorted(set(re.findall(r'href="(https://oversight\.house\.gov/wp-content/uploads/[^"]+\.pdf)"', page))):
        if u not in known and "Committee-Rules" not in u:
            new.append(("pdf", "", u))
    return new


def pdf_path(slug, d):
    return PDF_DIR / f"{slug}-{d}.pdf"


def download_all():
    PDF_DIR.mkdir(parents=True, exist_ok=True)
    for slug, _w, _k, d, _e, url in ITEMS:
        p = pdf_path(slug, d)
        if p.exists():
            continue
        data = fetch(DOWNLOAD.get(slug, url), timeout=300)
        if not data.startswith(b"%PDF-"):
            raise RuntimeError(f"{slug}: not a PDF (blocked or interstitial?)")
        p.write_bytes(data)


def extract_text(slug, d):
    out = TEXT_DIR / f"{slug}-{d}.txt"
    if out.exists():
        return out.read_text()
    import pypdf  # only needed when the cache is cold
    reader = pypdf.PdfReader(str(pdf_path(slug, d)))
    text = "\n".join((pg.extract_text() or "") for pg in reader.pages)
    TEXT_DIR.mkdir(parents=True, exist_ok=True)
    out.write_text(text)
    return text


# ── matching ─────────────────────────────────────────────────────

def clean(text):
    """Drop transcript line numbers (trailing)."""
    return "\n".join(re.sub(r"\s+\d{1,2}\s*$", "", ln) for ln in text.splitlines())


def ngrams(tokens, lo=1, hi=4, *, person):
    """n-grams that may end where they do (_match.ends_name): none followed
    by a generational suffix ("Donald Trump Jr." yields "donald trump jr",
    never "donald trump") and, with person=True, none followed by an
    organisation head word ("Melinda Gates Foundation" never yields
    "melinda gates"). The _match guards only see whole names, so the n-gram
    split must apply them."""
    out = set()
    for n in range(lo, hi + 1):
        for i in range(len(tokens) - n + 1):
            gram = tokens[i:i + n]
            if ends_name(gram, tokens[i + n] if i + n < len(tokens) else "", person=person):
                out.add(" ".join(gram))
    return out


def entity_tokens(entities):
    toks = set()
    for e in entities.values():
        for n in [e["name"], *(e.get("aliases") or [])]:
            toks |= {t for t in normalize(n).split() if len(t) >= 4}
    return toks


def match_text(text, entities, name_toks, fuzzy=True):
    """Return (exact matches {eid: Match}, fuzzy matches {eid: Match}).

    People are matched against n-grams cut with the organisation-head-word
    guard, everything else against n-grams without it ("Barclays Bank" still
    names Barclays). n-grams that normalise to one key ("mr jamie dimon",
    "jamie dimon") share one identity: the same name, not a tie.
    The text is searched as is and with possessives split off
    (split_possessive), so "Elon Musk's" and "Victoria's Secret" both match."""
    text = clean(text)
    streams = [normalize(text).split(), normalize(split_possessive(text)).split()]
    runs = [normalize(run).split() for run in CAP_RUN.findall(text)] if fuzzy else []
    exact, fz = {}, {}
    for person in (True, False):
        ents = {k: v for k, v in entities.items() if is_person(v) == person}
        if not ents:
            continue
        grams = set().union(*(ngrams(t, person=person) for t in streams))
        m = Matcher(sorted(grams), lambda g: [g], ident=normalize)
        cap = {g for toks in runs for g in ngrams(toks, 2, 4, person=person)
               if fuzzable(g) and set(g.split()) & name_toks}
        m.fuzzy_keys = sorted(cap & set(m.index))
        for k, v in m.match_entities(ents).matches.items():
            (exact if v.method in ("exact", "alias") else fz)[k] = v
    return exact, fz


# ── estate load file (ticket 27) ─────────────────────────────────

# Metadata columns matched against entity names. Custodian/Source is left out:
# it is Epstein on every row. Party columns hold "Last, First" or
# "Name <address>" values; title columns are free text and are never flipped.
EMAIL_PARTY_COLUMNS = {"Email From", "Email To", "Email CC", "Email BCC"}
PARTY_COLUMNS = ["Author", *sorted(EMAIL_PARTY_COLUMNS)]
TITLE_COLUMNS = ["Email Subject/Title", "Document Title", "Original Filename"]
LOAD_FILE_COLUMNS = PARTY_COLUMNS + TITLE_COLUMNS
ADDRESS = re.compile(r"<[^>]*>|\S+@\S+")
LAST_FIRST = re.compile(r"^([^,]+),\s*([^,]+)$")
LOAD_FILE_SOURCE = "House Oversight Committee, Epstein estate records (2025-11-12)"
EMAIL_EXTENSIONS = {"msg", "eml"}
MDY = re.compile(r"^(\d{2})/(\d{2})/(\d{4})$")


@dataclass(frozen=True)
class LoadHit:
    bates: str
    entity: str
    column: str


def party_names(value):
    """A party column's names, address parts dropped, each "Last, First" also
    given as "First Last"."""
    out = []
    for part in re.split(r"[;\n]", ADDRESS.sub(" ", value)):
        p = part.strip()
        if not p:
            continue
        out.append(p)
        m = LAST_FIRST.match(p)
        if m:
            out.append(f"{m.group(2)} {m.group(1)}")
    return out


def match_load_rows(rows, entities):
    """Exact name/alias hits in each row's metadata columns, as LoadHits."""
    name_toks = entity_tokens(entities)
    found = []
    for r in rows:
        for col in LOAD_FILE_COLUMNS:
            value = (r.get(col) or "").strip()
            if not value:
                continue
            text = "\n".join(party_names(value)) if col in PARTY_COLUMNS else value
            exact, _ = match_text(text, entities, name_toks, fuzzy=False)
            found += [LoadHit(r["Bates Begin"], e, col) for e in sorted(exact)]
    return found


def read_load_file(path, sha256):
    """The load file's rows, parsed as CSV data only. Exits when the file is
    missing or is not the pinned copy."""
    path = Path(path)
    if not path.exists():
        sys.exit(f"load file {path} not found. Fetch {LOAD_FILE['raw_url']} into "
                 f"{_cache.display(LOAD_FILE_CACHE)} (sha256 {sha256}).")
    got = hashlib.sha256(path.read_bytes()).hexdigest()
    if got != sha256:
        sys.exit(f"load file {path}: sha256 {got} is not the pinned {sha256}")
    with path.open(encoding="utf-8", errors="replace", newline="") as f:
        return list(csv.DictReader(f))


def iso_date(mdy):
    """The load file's MM/DD/YYYY as YYYY-MM-DD; None when blank or malformed."""
    m = MDY.match(mdy.strip())
    return f"{m.group(3)}-{m.group(1)}-{m.group(2)}" if m else None


def load_file_documents(rows, hits, keep, entities):
    """(docs, evidence) for the kept rows. Every matched entity is in
    `mentions`; only email parties (strength "email") and authors
    ("documentary") get a citation. Descriptions are built from roles, entity
    names, extension and year: never from the row's own text."""
    by_row = {}
    for x in hits:
        by_row.setdefault(x.bates, {}).setdefault(x.entity, set()).add(x.column)
    docs, evidence = {}, {}
    for r in rows:
        bid = r["Bates Begin"]
        if bid not in keep or bid not in by_row:
            continue
        ext = (r.get("Document Extension") or "").strip().lower()
        is_email = ext in EMAIL_EXTENSIONS
        d = iso_date(r.get("Date Sent") or "") if is_email else None
        d = d or iso_date(r.get("Date Created") or "")
        ents = by_row[bid]
        name = lambda e: entities[e]["name"]  # noqa: E731
        party = sorted(e for e, c in ents.items() if c & EMAIL_PARTY_COLUMNS)
        author = sorted(e for e, c in ents.items() if "Author" in c)
        titled = sorted(e for e, c in ents.items() if c.isdisjoint(PARTY_COLUMNS))
        roles = []
        if party:
            roles.append("with " + ", ".join(map(name, party)) + " as a party")
        if author:
            roles.append("authored by " + ", ".join(map(name, author)))
        if titled:
            roles.append("whose title or filename names " + ", ".join(map(name, titled)))
        kind = "email" if is_email else f"file ({ext or 'no extension'})"
        year = f" ({d[:4]})" if d else ""
        docs[bid] = {
            "description": f"Epstein estate {kind} {'; '.join(roles)}{year}",
            "doc_type": "email" if is_email else "unknown",
            "source": LOAD_FILE_SOURCE,
            "bates_range": f"{bid}-{r['Bates End']}",
            "mentions": set(ents),
        }
        if d:
            docs[bid]["date"] = d
        for e in party:
            evidence.setdefault(e, {})[bid] = "email"
        for e in author:  # an author who is also an email party keeps "email"
            evidence.setdefault(e, {}).setdefault(bid, "documentary")
    return docs, evidence


def apply_load_file(path, entities, docs, evidence, provenance):
    """Add the KEEP rows' documents and citations; return every match for the
    review printout. The CSV is read whenever KEEP is non-empty, so a run
    without --load-file never drops kept rows."""
    if not (KEEP or path):
        return []
    path = path or LOAD_FILE_CACHE
    rows = read_load_file(path, LOAD_FILE["sha256"])
    hits = match_load_rows(rows, entities)
    ldocs, lev = load_file_documents(rows, hits, KEEP, entities)
    lost = sorted(set(KEEP) - set(ldocs))
    if lost:
        sys.exit(f"KEEP rows no longer match an entity: {lost}")
    docs.update(ldocs)
    for e, cites in lev.items():
        evidence.setdefault(e, {}).update(cites)
    got = date.fromtimestamp(Path(path).stat().st_mtime).isoformat()
    provenance.append(f"{LOAD_FILE['name']}  gist {LOAD_FILE['gist']} revision {LOAD_FILE['revision']} "
                      f"(created {LOAD_FILE['gist_created']})")
    provenance.append(f"  raw {LOAD_FILE['raw_url']}")
    provenance.append(f"  retrieved {got}  sha256 {LOAD_FILE['sha256']}")
    return hits


def footnote_context(lines, i):
    """The footnote holding line i: back to its start, forward to the next."""
    lo = i
    while lo > max(0, i - 8) and not FOOTNOTE_START.match(lines[lo]):
        lo -= 1
    if not FOOTNOTE_START.match(lines[lo]):
        lo = i  # no footnote start nearby: never reach back into body text
    hi = i + 1
    while hi < min(len(lines), i + 8) and not FOOTNOTE_START.match(lines[hi]) and lines[hi].strip():
        hi += 1
    return "\n".join(lines[lo:hi])


CITE_END = re.compile(r"\)\s*;|available at")


def citation_segments(footnote):
    """(EFTA ID, its own citation) pairs: from the ID to the end of the
    parenthetical description that follows it ("...); " or the next URL)."""
    flat = " ".join(footnote.split())
    for m in EFTA_RE.finditer(flat):
        rest = flat[m.start():]
        end = CITE_END.search(rest)
        yield m.group(), rest[:end.start()] if end else rest


# ── output ───────────────────────────────────────────────────────

def cue_str(s):
    return json.dumps(s, ensure_ascii=False)


def mentions_cue(keys):
    return "{" + ", ".join(f"{k}: true" for k in sorted(keys)) + "}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--offline", action="store_true", help="no discovery, no downloads")
    ap.add_argument("--dry-run", action="store_true", help="print, do not write CUE")
    ap.add_argument("--load-file", metavar="PATH", type=Path,
                    help=f"estate load file to read (default {_cache.display(LOAD_FILE_CACHE)}); "
                         "also prints every matched row for the KEEP review")
    args = ap.parse_args()

    if not args.offline:
        for kind, lm, u in discover():
            print(f"DISCOVER {kind} {lm} {u}")
        download_all()

    entities = load_entities()
    name_toks = entity_tokens(entities)
    # Ticket 28: IDs another file owns (scripts/_docs.py) get only `mentions`
    # here; IDs this file owns from a previous run are ours to rewrite.
    registry = load_registry()
    registered_elsewhere = owned_elsewhere(DOCS_OUT.name, registry)
    ours = {doc_id(s, d) for s, _w, _k, d, _e, _u in ITEMS} | set(BATES) | set(KEEP)
    prev_owned = owned_by(DOCS_OUT.name, registry)

    docs = {}       # doc_id -> dict
    evidence = {}   # eid -> {doc_id: strength}
    fuzzy_report = []
    provenance = []

    for slug, witness, kind, d, eid, url in ITEMS:
        did = doc_id(slug, d)
        p = pdf_path(slug, d)
        sha = hashlib.sha256(p.read_bytes()).hexdigest()
        text = extract_text(slug, d)
        exact, fz = match_text(text, entities, name_toks)
        mentions = set(exact)
        if eid:
            mentions.add(eid)
        strength = "documentary" if kind in ("report", "nonappearance") else "testimonial"
        docs[did] = {
            "description": description(witness, kind, d),
            "doc_type": "report" if kind == "report" else "deposition",
            "source": SOURCE,
            "date": d,
            "url": url,
            "mentions": mentions,
        }
        for e in mentions:
            evidence.setdefault(e, {})[did] = strength
        for e, mt in sorted(fz.items()):
            if e not in mentions:
                fuzzy_report.append((did, e, mt.entity_name, mt.source_name, round(mt.score, 3)))
        got = date.fromtimestamp(p.stat().st_mtime).isoformat()
        provenance.append(f"{did}  retrieved {got}  sha256 {sha}")
        if kind == "report":
            report_text = clean(text)

    # Bates pages reproduced in the report
    for bid, b in BATES.items():
        docs[bid] = {k: v for k, v in b.items() if k != "mentions"} | {
            "doc_type": "unknown", "mentions": set(b["mentions"])}
        for e in b["mentions"]:
            evidence.setdefault(e, {})[bid] = "documentary"

    # Estate load-file rows listed in KEEP (ticket 27).
    load_hits = apply_load_file(args.load_file, entities, docs, evidence, provenance)

    # EFTA IDs cited in the report
    lines = report_text.splitlines()
    efta_ctx = {}
    for i, ln in enumerate(lines):
        if EFTA_RE.search(ln):
            for ef, seg in citation_segments(footnote_context(lines, i)):
                if seg not in efta_ctx.setdefault(ef, []):
                    efta_ctx[ef].append(seg)
    efta_occ = len(EFTA_RE.findall(report_text))
    efta_unattached = []
    for ef in sorted(efta_ctx):
        ctx = "\n".join(efta_ctx[ef])
        exact, _ = match_text(ctx, entities, name_toks, fuzzy=False)
        if ef in registered_elsewhere:
            docs[ef] = {"mentions": set(exact), "only_mentions": True}
        else:
            docs[ef] = {
                "description": "EFTA document cited in the House Oversight majority report (2026-11-10)",
                "doc_type": "efta_release",
                "source": EFTA_SOURCE,
                "mentions": set(exact),
            }
        if not exact:
            efta_unattached.append(ef)
        for e in exact:
            evidence.setdefault(e, {})[ef] = "documentary"

    # Never contradict an existing evidence strength on the same key.
    skipped = []
    for e, cites in evidence.items():
        have = entities[e].get("evidence") or {}
        for k in list(cites):
            if k in have and have[k] != cites[k] and k not in ours and k not in prev_owned:
                skipped.append((e, k, have[k], cites[k]))
                del cites[k]

    # Any item (not only EFTA stubs) that another file owns: mentions only.
    for did, v in docs.items():
        if did in registered_elsewhere and not v.get("only_mentions"):
            docs[did] = {"mentions": v["mentions"], "only_mentions": True}

    # ── summary for the ticket Comments ──
    print(f"items: {len(ITEMS)}  bates: {len(BATES)}  efta: {len(efta_ctx)} unique / {efta_occ} occurrences")
    print(f"efta already registered: {sorted(k for k in efta_ctx if k in registered_elsewhere)}")
    print(f"efta with no entity named in its citation: {len(efta_unattached)} {efta_unattached}")
    before = {e for e, v in entities.items() if set(v.get("evidence") or {}) & registered_elsewhere}
    gaining = {e for e, c in evidence.items() if c}
    print(f"entities cited: {len(gaining)}; newly documented: {sorted(gaining - before)}")
    for did in sorted(docs):
        if not docs[did].get("only_mentions") and not did.startswith("EFTA"):
            print(f"  {did}: {len(docs[did]['mentions'])} mentions")
    print("fuzzy (not written):")
    for row in fuzzy_report:
        print("  ", row)
    print("strength conflicts skipped:", skipped)
    if args.load_file:
        rows_hit = sorted({x.bates for x in load_hits})
        print(f"load file: {len(rows_hit)} rows match an entity; {len(KEEP)} kept")
        for x in sorted(load_hits, key=lambda x: (x.bates, x.entity, x.column)):
            print(f"  {x.bates}  {x.entity:<20} {x.column:<20} {'KEEP' if x.bates in KEEP else 'drop'}")
    for line in provenance:
        print("  ", line)

    if args.dry_run:
        return

    n_new_efta = sum(1 for k, v in docs.items() if k.startswith("EFTA") and not v.get("only_mentions"))
    out = [
        "// Generated by scripts/house_oversight_sweep.py; do not edit by hand.",
        "// Source: SRC-005 House Oversight Committee (https://oversight.house.gov/), ADR-008.",
        "// Provenance (ADR-001): each item's PDF (url field) as retrieved into the gitignored",
        "// .cache/oversight/ (retrieval date = cached file mtime). Text is extracted there only.",
        *[f"//   {line}" for line in provenance],
        f"// Items: {len(ITEMS)} transcripts/report, {len(BATES)} Bates item, "
        f"{n_new_efta} EFTA stubs (+{len(efta_ctx) - n_new_efta} registered elsewhere: mentions only), "
        f"{len(KEEP)} estate load-file rows (KEEP).",
        "// Load-file rows: metadata (author, email parties, titles) names an entity, and the row",
        "// is listed in the script's hand-maintained KEEP set. Only Bates IDs, dates, extensions",
        "// and entity keys come from the load file.",
        "// mentions: exact name/alias matches (scripts/_match.py) plus each transcript's witness.",
        "package creeps",
        "",
        "documents: {",
    ]
    for did in sorted(docs, key=lambda k: (k.startswith("EFTA"), k)):
        v = docs[did]
        if v.get("only_mentions"):
            out.append(f"\t{cue_str(did)}: mentions: {mentions_cue(v['mentions'])}")
            continue
        if did.startswith("EFTA"):
            out.append(f"\t{cue_str(did)}: {{description: {cue_str(v['description'])}, doc_type: "
                       f"{cue_str(v['doc_type'])}, source: {cue_str(v['source'])}, "
                       f"mentions: {mentions_cue(v['mentions'])}}}")
            continue
        out.append(f"\t{cue_str(did)}: {{")
        for f in ("description", "doc_type", "source", "bates_range", "date", "url"):
            if f in v:
                out.append(f"\t\t{f}: {cue_str(v[f])}")
        out.append(f"\t\tmentions: {mentions_cue(v['mentions'])}")
        out.append("\t}")
    out.append("}")
    DOCS_OUT.write_text("\n".join(out) + "\n")

    ev = [
        "// Generated by scripts/house_oversight_sweep.py; do not edit by hand.",
        "// SRC-005 evidence citations (ADR-005/008): testimonial for transcripts,",
        "// documentary for the majority report, the non-appearance record, and the",
        "// EFTA/Bates documents the report cites (attached to entities named in that",
        "// citation). Estate load-file rows: \"email\" for an email party, \"documentary\"",
        "// for the author. Every key resolves to a registered #Document.",
        "package creeps",
        "",
        "entities: {",
    ]
    for e in sorted(evidence):
        cites = evidence[e]
        if not cites:
            continue
        body = ", ".join(f"{cue_str(k)}: {cue_str(cites[k])}" for k in sorted(cites))
        ev.append(f"\t{e}: evidence: {{{body}}}")
    ev.append("}")
    EVID_OUT.write_text("\n".join(ev) + "\n")
    subprocess.run(_cue_cmd() + ["fmt", str(DOCS_OUT), str(EVID_OUT)], cwd=REPO, check=True)
    print(f"wrote {DOCS_OUT.name} ({len(docs)} docs), {EVID_OUT.name} ({sum(map(len, evidence.values()))} citations)")


if __name__ == "__main__":
    main()
