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
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import urllib.request
from datetime import date
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPTS))  # -I drops the script dir; _match is ours
from _match import Matcher, _cue_cmd, fuzzable, load_entities, normalize  # noqa: E402
from _docs import load_registry, owned_by, owned_elsewhere  # noqa: E402

REPO = SCRIPTS.parent
CACHE = REPO / ".cache" / "oversight"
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

POSSESSIVE = re.compile(r"(?<=\w)['’]s\b")
SUFFIX_TOKENS = {"jr", "sr", "ii", "iii", "iv"}


def clean(text):
    """Drop transcript line numbers (trailing)."""
    return "\n".join(re.sub(r"\s+\d{1,2}\s*$", "", ln) for ln in text.splitlines())


def depossess(text):
    """Strip possessive 's: "Elon Musk's" -> "Elon Musk" (normalize() would
    give "musks"). Used alongside the plain text, never instead of it, so a
    name that has an apostrophe ("Victoria's Secret") still matches."""
    return POSSESSIVE.sub("", text)


def ngrams(tokens, lo=1, hi=4):
    """n-grams, except one followed by a generational suffix: "Donald Trump
    Jr." yields "donald trump jr" but never "donald trump" (the _match
    Jr/Sr guard only sees whole names, so the n-gram split must keep it)."""
    out = set()
    for n in range(lo, hi + 1):
        for i in range(len(tokens) - n + 1):
            nxt = tokens[i + n] if i + n < len(tokens) else ""
            if nxt in SUFFIX_TOKENS:
                continue
            out.add(" ".join(tokens[i:i + n]))
    return out


def entity_tokens(entities):
    toks = set()
    for e in entities.values():
        for n in [e["name"], *(e.get("aliases") or [])]:
            toks |= {t for t in normalize(n).split() if len(t) >= 4}
    return toks


def match_text(text, entities, name_toks, fuzzy=True):
    """Return (exact matches {eid: Match}, fuzzy matches {eid: Match})."""
    text = clean(text)
    grams = ngrams(normalize(text).split()) | ngrams(normalize(depossess(text)).split())
    m = Matcher(sorted(grams), lambda g: [g], ident=lambda g: g)
    cap = set()
    if fuzzy:
        for run in CAP_RUN.findall(text):
            toks = normalize(run).split()
            for g in ngrams(toks, 2, 4):
                if fuzzable(g) and set(g.split()) & name_toks:
                    cap.add(g)
    m.fuzzy_keys = sorted(cap & set(m.index))
    res = m.match_entities(entities)
    exact = {k: v for k, v in res.matches.items() if v.method in ("exact", "alias")}
    fz = {k: v for k, v in res.matches.items() if v.method == "fuzzy"}
    return exact, fz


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
    ours = {doc_id(s, d) for s, _w, _k, d, _e, _u in ITEMS} | set(BATES)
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
        f"{n_new_efta} EFTA stubs (+{len(efta_ctx) - n_new_efta} registered elsewhere: mentions only).",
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
        "// citation). Every key resolves to a registered #Document.",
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
