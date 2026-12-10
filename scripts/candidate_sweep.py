#!/usr/bin/env python3
"""Candidate sweep: candidate feeds -> .kb/candidates.cue (ADR-004/006/009/011).

Ticket 17. Reads only local caches; the network is used only with --duggan
(DugganUSA, needs a key) or --refresh-registry (rhowardstone).

Candidate feeds (raise candidates):
  SRC-003 Epstein Exposed v2 persons  .cache/exposed/persons-*.csv
          An EXTRACTION. Gives doc_count, flight_count and `category`.
  SRC-004 rhowardstone v6 registry    .cache/rhowardstone/persons_registry-*.json
          A LEAD only (ADR-009): never counted, names and slugs only.
  SRC-025 IRS Form 990 returns         .cache/irs990/ (scripts/irs990_sweep.py)
          People named in registered IRS990-* returns (officers, directors,
          trustees, key employees; ticket 67). An EXTRACTION, source key
          doc:irs_990, value the smallest registered return ID. Never a public
          basis: a 990-only candidate is always hashed, and on a record that
          is plain on another basis the doc:irs_990 value is hashed. Without the cache,
          earlier doc:irs_990 values are kept.

Corroboration (ADR-011; each an extraction, value = document ID):
  doc:house_oversight  registered HOC-* documents, text in .cache/oversight/text/
  doc:senate_finance   SFC-wyden-report-2026-08-04, .cache/senate-finance/report.txt
  duggan_usa           DugganUSA name search for the top 100 pending candidates
                       (--duggan-top N; 0 = every pending candidate)
                       by Exposed doc count; EFTA IDs only (ADR-010). Cache in
                       .cache/duggan-names/ (scripts/_duggan_client.py).
  doc:doj_ocr          with --doj-ocr: kabasshouse DOJ OCR corpus (SRC-023,
                       ADR-013), .cache/doj-ocr/ from scripts/doj_ocr_fetch.py,
                       refused unless it matches the pinned sha256s. Every
                       pending, unprotected candidate; value the smallest EFTA
                       ID. Only kabasshouse's own OCR counts: photo rows are
                       skipped and rhowardstone's Tesseract rows are a lead
                       (counted in the log only). Without the flag, earlier
                       doc:doj_ocr values are kept.
  A document counts only if it is a registered #Document and its own text
  contains the candidate's full name or a full-name alias, exactly, after
  normalisation (never a surname, never fuzzy). One value per source: the
  smallest matching ID. CourtListener (cache holds party lists of dockets
  that are not registered #Documents) and grand jury transcripts (no text is
  held, by design) are not used.

Privacy (ADR-011). A sweep-raised candidate is committed in plain text only
when Epstein Exposed puts the person in a public-figure category
(PUBLIC_CATEGORIES), the Exposed bio has no victim/minor wording and
rhowardstone has no victim/minor tag; or when a reviewer set
`public_basis: "human_verified"` on the record. Everyone else is committed
only by key_hash: no name, leads or counts, and every extraction value
hashed. Names, plain values and counts live in the canonical local names
file outside the repo, $UNIFY_STATE_DIR/candidates.local.cue (ticket 40,
docs/agents/local-names-file.md); .kb/candidates.local.cue is a gitignored
symlink to it (`just names-link`). Each write backs up the previous copy.
Logs print counts only.

Merge rules: promoted records and human nominations keep their status (the
sweep fills extractions, leads and counts on human nominations only);
rejected/excluded are re-opened only on a new extraction source (protected
ones never); pending sweep records are rewritten each run, kept when no
longer seen, dropped when their name or alias now matches an entity's name
or alias exactly. A fuzzy match with an entity (e.g. one letter apart) is
kept pending with possible_duplicate_of for a human to resolve (ticket 57).
Output is sorted; a second run on the same day is a no-op.

A change to intake or dedup that hashes a name for the first time fails
`just privacy-check` wherever that name already appears in tracked text (ticket
notes, docs). Run `just privacy-check` after such a change, before the full
`just check`. `just candidate <hash>` shows one record's sources without its
name (ticket 62).

Usage:
  python3 -I scripts/candidate_sweep.py              # write candidates.cue
  python3 -I scripts/candidate_sweep.py --dry-run    # report only
  python3 -I scripts/candidate_sweep.py --date YYYY-MM-DD
  python3 -I scripts/candidate_sweep.py --duggan     # query DugganUSA for uncached names
  python3 -I scripts/candidate_sweep.py --doj-ocr    # also search the DOJ OCR corpus
  python3 -I scripts/candidate_sweep.py --refresh-registry  # re-download SRC-004
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
import unicodedata
from datetime import datetime, timezone

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _cache  # noqa: E402
import _doj_ocr  # noqa: E402
import _duggan_client  # noqa: E402
import _irs990  # noqa: E402
import _match  # noqa: E402
import epstein_exposed_sweep as exposed  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parent.parent
KB = REPO / ".kb"
OUT = KB / "candidates.cue"
# One canonical names file for every worktree (ticket 40); .kb links to it.
STATE = pathlib.Path(os.environ.get("UNIFY_STATE_DIR") or pathlib.Path.home() / ".local/state/unify-graph")
LOCAL = STATE / "candidates.local.cue"
KB_LOCAL = KB / "candidates.local.cue"
RHS_CACHE = _cache.cache_dir("rhowardstone")

SRC_EXPOSED = "epstein_exposed"     # extraction (same key as external_ids)
SRC_RHS = "rhowardstone_v6"         # lead only (ADR-009)
SRC_DUGGAN = "duggan_usa"           # extraction, EFTA IDs only (ADR-010/011)
SRC_DOJ_OCR = "doc:doj_ocr"         # extraction, EFTA IDs only (ADR-013, SRC-023)
SRC_IRS990 = "doc:irs_990"          # feed + extraction, IRS990-* document IDs (SRC-025, ticket 67)
PROTECTED = ("victim_not_self_identified", "minor")
# Entity a pending candidate may duplicate (fuzzy name match), for review (ticket 57).
DUP = "possible_duplicate_of"
# Entities a reviewer decided the candidate is not (keep apart); never flagged again.
APART = "kept_apart_from"
DUGGAN_TOP = 100

# Held document text -> (extraction source key, registered document ID).
DOC_TEXTS = [
    ("doc:house_oversight", _cache.cache_dir("oversight") / "text", "*.txt", lambda p: f"HOC-{p.stem}"),
    ("doc:senate_finance", _cache.cache_dir("senate-finance"), "report.txt",
     lambda p: "SFC-wyden-report-2026-08-04"),
]

# Exposed `category` values that mark a public figure or public role holder.
# Conservative on purpose: associate, business, legal, academic, socialite,
# staff, military-intelligence, social, other and person-of-interest are NOT
# public by category alone (they include employees, counsel and people only
# mentioned). Keep in sync with #PublicBasis in .kb/candidates.cue.
PUBLIC_CATEGORIES = ("celebrity", "politician", "royalty")
VICTIM_WORDS_RE = re.compile(
    r"\b(victims?|survivors?|accusers?|minors?|underage|girls?|abused|trafficked|"
    r"jane does?|plaintiffs?)\b", re.I)

BEGIN = "// BEGIN GENERATED by scripts/candidate_sweep.py"
END = "// END GENERATED"

SLUG_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9-]*$")
EFTA_RE = re.compile(r"^EFTA\d{8}$")
PLACEHOLDER_RE = re.compile(
    r"[#\d\[\]?*/;:]|\(b\)|\b(redacted|unknown|unidentified|unnamed|withheld|"
    r"jane does?|john does?)\b", re.I)
# Titles and forms of address: "Mr. Jones", "Judge Kaplan" or "President
# Clinton" are surname-only once the title is removed.
TITLES = {"mr", "mrs", "ms", "mx", "miss", "dr", "prof", "professor", "sir", "dame",
          "judge", "justice", "president", "senator", "sen", "rep", "governor", "gov",
          "sgt", "lt", "capt", "captain", "officer", "agent", "detective", "det",
          "hon", "honorable", "rev", "reverend", "father", "lord", "lady"}
# Roles and generic descriptions, not names (mostly FBI/BOP/court records).
ROLE_WORDS = {"lieutenant", "officer", "offcr", "coordinator", "psychologist", "technician",
              "counsel", "personnel", "staff", "assistant", "witness", "witnesses",
              "supervisor", "supervisors", "examiner", "companion",
              "expert", "attorney", "attorneys", "redaction", "operations", "watch",
              "patient", "inmate", "inmates", "juror", "warden", "company", "inc", "llc", "ltd",
              "holding", "holdings", "office", "management", "manager", "chef", "husband",
              "blog", "author", "guard", "service", "passenger", "flight", "show"}


POSTNOMINAL_RE = re.compile(r",?\s+(esq|md|m\.d|phd|ph\.d|psy\.d|psyd|cpa)\.?$", re.I)


def display_name(name: str) -> str:
    """Tidy a source name: drop parentheticals and post-nominals, turn
    "Last, First" into "First Last". "Jane Roe (Chef)" -> "Jane Roe",
    "Roe, Jane" -> "Jane Roe", "John Q. Public, Jr." -> "John Q. Public Jr."."""
    out = re.sub(r"\s*\([^)]*\)\s*", " ", name).strip() or name
    out = POSTNOMINAL_RE.sub("", out).strip()
    out = re.sub(r",\s*(jr|sr|ii|iii|iv)\.?$", r" \1", out, flags=re.I)
    parts = [x.strip() for x in out.split(",")]
    if len(parts) == 2 and all(parts):
        out = f"{parts[1]} {parts[0]}"
    return out


# ── helpers ──────────────────────────────────────────────────────

def key_of(s: str) -> str:
    """Candidate key recipe from the .kb/candidates.cue header."""
    return re.sub(r"[^a-z0-9]+", "_", unicodedata.normalize("NFKD", s)
                  .encode("ascii", "ignore").decode().lower()).strip("_")


def sha(salt: str, *parts: str) -> str:
    return "sha256:" + hashlib.sha256(":".join((salt,) + parts).encode()).hexdigest()


def clean(s: str) -> str:
    """Untrusted text placed in CUE strings: no control chars or backslashes."""
    s = "".join(ch for ch in (s or "") if ch.isprintable())
    return re.sub(r"\s+", " ", s.replace("\\", "")).strip()


def cue_cmd():
    return ["mise", "exec", "--", "cue"] if shutil.which("mise") else ["cue"]


def unusable(name: str) -> str | None:
    """Reason a name cannot be a candidate (ADR-004 excluded class), or None."""
    if PLACEHOLDER_RE.search(name) or re.search(r"[(),]", name):
        return "redacted"
    toks = _match.normalize(name).split()
    if set(toks) & ROLE_WORDS:
        return "surname_only_or_unresolvable"   # a role, not a name
    words = [_match.normalize(w) for w in name.split()]
    while words and words[0] in TITLES:
        words = words[1:]
    if len(words) < 2:
        return "surname_only_or_unresolvable"   # one word, even if hyphenated ("Anne-Marie")
    while toks and toks[0] in TITLES:
        toks = toks[1:]
    if len(toks) < 2:
        return "surname_only_or_unresolvable"   # "Mr. Jones", "Bono"
    if all(len(t) == 1 for t in toks[:-1]):
        return "surname_only_or_unresolvable"   # "J. Smith", "J. R. Smith"
    return None


def nickname_of_entity(name: str, by_surname) -> bool:
    """Same surname and one first name a prefix of the other ("Alex Acosta" vs
    "Alexander Acosta"): a near-duplicate of an existing entity (ADR-004 rule 1)."""
    toks = [t for t in _match.normalize(name).split() if t not in _match.SUFFIXES]
    if len(toks) < 2 or len(toks[0]) < 3:
        return False
    for first in by_surname.get(toks[-1], ()):
        if first != toks[0] and (first.startswith(toks[0]) or toks[0].startswith(first)):
            return True
    return False


def entity_dedup(matcher, names):
    """Dedup verdict for a candidate's names against the entities (ADR-004
    rule 1, ticket 57): ("drop", None) for an exact or alias match, or a tie
    in the exact tier; ("review", entity id) for a fuzzy match, which a human
    resolves (merge as an alias, or keep apart); ("tie", entity id) for a
    fuzzy tie, flagged with the smallest competing id; (None, None) for no
    match."""
    m, competing = matcher.match_one(names)
    if m:
        return ("drop", None) if m.method in ("exact", "alias") else ("review", m.record["id"])
    if not competing:
        return None, None
    if any(_match.normalize(n) in matcher.index for n in names):
        return "drop", None
    ids = sorted(rid for n in competing for rid in matcher.index.get(_match.normalize(n), {}))
    return "tie", ids[0]


def variants(names):
    """Names plus forms without single-letter initials / middle names."""
    out = []
    for n in names:
        toks = _match.normalize(n).split()
        if len(toks) < 2:
            continue
        out.append(n)
        no_init = [t for t in toks if len(t) > 1 or t in _match.SUFFIXES]
        if len(no_init) >= 2 and no_init != toks:
            out.append(" ".join(no_init))
        if len(no_init) >= 3:
            out.append(" ".join([no_init[0], no_init[-1]]))
    return list(dict.fromkeys(out))


# ── full-name search in held text ────────────────────────────────

class TokenIndex:
    """One document's text as a single normalised token stream
    (_match.doc_tokens), indexed by token so an exact multi-token name lookup
    is cheap."""

    def __init__(self, text: str):
        self.toks = _match.doc_tokens(text)
        self.pos = {}
        for i, t in enumerate(self.toks):
            self.pos.setdefault(t, []).append(i)

    def has(self, name_toks) -> bool:
        return any(_match.name_at(self.toks, i, name_toks) for i in self.pos.get(name_toks[0], ()))


def full_names(names):
    """Normalised token lists of the usable full names (>= 2 tokens, not
    surname-only or initial+surname)."""
    out = []
    for n in names:
        if unusable(n):
            continue
        toks = _match.normalize(n).split()
        if len(toks) >= 2 and toks not in out:
            out.append(toks)
    return out


def load_doc_texts(registered):
    """{source: [(doc_id, TokenIndex)]} for held texts of registered documents."""
    out, stats = {}, {}
    for src, d, glob, to_id in DOC_TEXTS:
        for p in sorted(d.glob(glob)) if d.exists() else []:
            doc = to_id(p)
            if doc not in registered:
                stats[f"doc_text_unregistered.{src}"] = stats.get(f"doc_text_unregistered.{src}", 0) + 1
                continue
            out.setdefault(src, []).append((doc, TokenIndex(p.read_text(errors="replace"))))
        stats[f"doc_texts.{src}"] = len(out.get(src, []))
    return out, stats


# ── inputs ───────────────────────────────────────────────────────

def load_exposed():
    path = exposed.latest_cache()
    if path is None:
        sys.exit("ERROR: no .cache/exposed/persons-*.csv; run scripts/epstein_exposed_sweep.py first")
    persons, meta = exposed.load_persons(path=path)
    return persons, meta


def load_registry(refresh=False):
    found = sorted(RHS_CACHE.glob("persons_registry-????-??-??.json"))
    if refresh or not found:
        if not refresh:
            sys.exit("ERROR: no .cache/rhowardstone/persons_registry-*.json; use --refresh-registry")
        import rhowardstone_merge
        data = rhowardstone_merge.fetch_registry()
        RHS_CACHE.mkdir(parents=True, exist_ok=True)
        now = datetime.now(timezone.utc)
        path = RHS_CACHE / f"persons_registry-{now:%Y-%m-%d}.json"
        raw = json.dumps(data).encode()
        path.write_bytes(raw)
        path.with_suffix(".meta.json").write_text(json.dumps({
            "source": "SRC-004", "url": rhowardstone_merge.REGISTRY_URL,
            "fetched_at": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "sha256": hashlib.sha256(raw).hexdigest(), "rows": len(data)}, indent=2))
        found = [path]
    path = found[-1]
    raw = path.read_bytes()
    data = json.loads(raw)
    meta = {"path": str(path), "sha256": hashlib.sha256(raw).hexdigest(), "rows": len(data)}
    return data, meta


def load_existing():
    out = subprocess.run(cue_cmd() + ["export", ".", "-e", "candidates"], cwd=KB,
                         check=True, capture_output=True, text=True)
    return json.loads(out.stdout)


LOCAL_RE = re.compile(r"^_candidatesLocal: (\{.*\})\s*$", re.S | re.M)


def load_local():
    if (KB_LOCAL.exists() or KB_LOCAL.is_symlink()) and KB_LOCAL.resolve() != LOCAL.resolve():
        sys.exit(f"ERROR: {KB_LOCAL} is not a link to the canonical {LOCAL}; "
                 "run `just names-link` (docs/agents/local-names-file.md)")
    if not LOCAL.exists():
        return {"salt": "", "protected": {}, "hashed": {}}
    m = LOCAL_RE.search(LOCAL.read_text())
    if not m:
        sys.exit(f"ERROR: cannot parse {LOCAL}; expected the format this script writes")
    local = json.loads(m.group(1))
    local.setdefault("protected", {})
    local.setdefault("hashed", {})
    return local


def write_local(local):
    text = ("// GITIGNORED. Never commit: candidate names, plain values and salt\n"
            "// (ADR-009, ADR-011). Written by scripts/candidate_sweep.py; schema in\n"
            "// candidates.cue.\n"
            "package kb\n\n_candidatesLocal: "
            + json.dumps(local, indent="\t", sort_keys=True, ensure_ascii=False) + "\n")
    if not LOCAL.exists() or LOCAL.read_text() != text:
        if LOCAL.exists():
            bak = STATE / "names-backups" / datetime.now(timezone.utc).strftime(
                "candidates.local.%Y%m%dT%H%M%S.%fZ.cue")
            bak.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(LOCAL, bak)
        LOCAL.parent.mkdir(parents=True, exist_ok=True)
        LOCAL.write_text(text)
        return True
    return False


# ── sweep ────────────────────────────────────────────────────────

class Stats(dict):
    def inc(self, k, n=1):
        self[k] = self.get(k, 0) + n


def person_records(persons, registry):
    """Uniform source records."""
    recs = []
    for p in persons:
        cat = (p.get("category") or "").strip().lower()
        recs.append({"src": SRC_EXPOSED, "slug": p["slug"], "name": display_name(clean(p["name"])),
                     "aliases": [clean(a) for a in p["aliases"]],
                     "docs": p["document_count"], "flights": p["flight_count"],
                     "category": cat,
                     "victim_words": bool(VICTIM_WORDS_RE.search(p.get("short_bio") or "")),
                     "protected": None})
    for e in registry:
        slug, name = (e.get("slug") or "").strip(), display_name(clean(e.get("name") or ""))
        if not SLUG_RE.match(slug) or not name:
            continue
        cat = (e.get("category") or "").lower()
        recs.append({"src": SRC_RHS, "slug": slug, "name": name,
                     "aliases": [clean(a) for a in (e.get("aliases") or []) if isinstance(a, str)],
                     "docs": None, "flights": None, "category": "", "victim_words": False,
                     "protected": ("minor" if cat == "minor" else
                                   "victim_not_self_identified" if cat == "victim" else None)})
    return recs


def irs990_records(registered, root=None, stats=None):
    """People named in registered IRS 990 returns (SRC-025), one record per
    name, slug = the smallest return ID naming them. None when the cache has
    no filings manifest (another machine, CI): the caller carries old values."""
    root = root or _irs990.cache_root()
    manifest = _irs990.load_filings(root)
    if not manifest:
        return None
    by_key = {}
    for did in sorted(manifest):
        if did not in registered:
            continue
        xml = root / "xml" / _irs990.member_name(manifest[did]["object_id"])
        if not xml.exists():
            if stats is not None:
                stats.inc("irs990_xml_missing")
            continue
        for person in _irs990.parse(xml.read_bytes())["people"]:
            name = display_name(clean(person["name"]))
            if name.isupper():
                name = name.title()
            k = key_of(name)
            if k and k not in by_key:
                by_key[k] = {"src": SRC_IRS990, "slug": did, "name": name, "aliases": [],
                             "docs": None, "flights": None, "category": "",
                             "victim_words": False, "protected": None}
    return [by_key[k] for k in sorted(by_key)]


def carry_irs990(groups, existing, local, hash_of_key, stats):
    """Without the IRS 990 cache, keep each pending candidate's earlier
    doc:irs_990 value, so a sweep elsewhere does not erase it."""
    for key in doj_ocr_targets(groups, existing, hash_of_key):
        rec = existing.get(key)
        if rec is not None and "key_hash" not in rec:
            prev = (rec.get("extractions") or {}).get(SRC_IRS990)
        else:
            prev = ((local["hashed"].get(hash_of_key.get(key, "")) or {})
                    .get("extractions") or {}).get(SRC_IRS990)
        if prev:
            groups[key]["extractions"].setdefault(SRC_IRS990, prev)
            stats.inc("irs990_carried")


def hash_irs990_on_plain(records, salt, stats=None):
    """A plain record (public on another basis) commits its doc:irs_990 value
    hashed like a hashed record's (maintainer decision 2026-12-10: 990-named
    people are hashed always), so the committed file never ties a named
    person to a 990 return. Idempotent."""
    for r in records.values():
        v = (r.get("extractions") or {}).get(SRC_IRS990)
        if "key_hash" not in r and v and not v.startswith("sha256:"):
            r["extractions"][SRC_IRS990] = sha(salt, SRC_IRS990, v)
            if stats is not None:
                stats.inc("irs990_hashed_on_plain")


def keep_dates(records, existing, stats=None):
    """A record whose fields are unchanged apart from last_seen keeps its old
    date (ticket 83), so a sweep on a new day touches only records that
    changed. last_seen is the date of the last sweep that saw the record and
    changed it."""
    for k, r in records.items():
        old = existing.get(k)
        if old is None or "last_seen" not in old or r.get("last_seen") == old["last_seen"]:
            continue
        if {f: v for f, v in r.items() if f != "last_seen"} == \
                {f: v for f, v in old.items() if f != "last_seen"}:
            r["last_seen"] = old["last_seen"]
            if stats is not None:
                stats.inc("last_seen_kept")


def sweep(entities, recs, local_keys, stats):
    """Filter and merge source records into candidate groups."""
    ext_ids = {SRC_EXPOSED: set(), SRC_RHS: set()}
    for e in entities.values():
        x = e.get("external_ids") or {}
        if x.get("epstein_exposed"):
            ext_ids[SRC_EXPOSED].add(x["epstein_exposed"])
        if x.get("rhowardstone"):
            ext_ids[SRC_RHS].add(x["rhowardstone"])
    ents = [{"id": k, **v} for k, v in entities.items()]
    matcher = _match.Matcher(ents, _match.entity_names, ident=lambda e: e["id"])
    by_surname = {}
    for e in ents:
        for n in _match.entity_names(e):
            toks = [t for t in _match.normalize(n).split() if t not in _match.SUFFIXES]
            if len(toks) >= 2 and len(toks[0]) >= 3:
                by_surname.setdefault(toks[-1], set()).add(toks[0])

    kept = []
    for r in recs:
        s = r["src"]
        stats.inc(f"raw.{s}")
        if r["slug"] in ext_ids.get(s, ()):
            stats.inc(f"drop_entity_id.{s}")
            continue
        bad = unusable(r["name"])
        if bad:
            stats.inc(f"drop_{bad}.{s}")
            continue
        names = variants([r["name"]] + [a for a in r["aliases"] if not unusable(a)])
        verdict, eid = entity_dedup(matcher, names)
        if verdict == "drop":
            stats.inc(f"drop_entity_name.{s}")
            continue
        if eid:     # a fuzzy match is kept for review, never dropped (ticket 57)
            r = {**r, "dup": eid}
            stats.inc(f"flag_possible_duplicate{'_tie' if verdict == 'tie' else ''}.{s}")
        elif any(nickname_of_entity(n, by_surname) for n in names):
            stats.inc(f"drop_entity_nickname.{s}")
            continue
        kept.append(r)
        stats.inc(f"kept.{s}")

    # Union-find on exact normalised name/alias and on the key recipe.
    parent = list(range(len(kept)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    seen = {}
    for i, r in enumerate(kept):
        ks = {"n:" + _match.normalize(n) for n in [r["name"]] + r["aliases"] if not unusable(n)}
        ks.add("k:" + key_of(r["name"]))
        for k in sorted(ks):
            if k in seen:
                parent[find(i)] = find(seen[k])
            else:
                seen[k] = i
    groups = {}
    for i, r in enumerate(kept):
        groups.setdefault(find(i), []).append(r)

    out = {}
    for members in groups.values():
        by_src = {}
        for r in members:
            cur = by_src.get(r["src"])
            # one ID per source: the record with most documents, then slug;
            # for IRS 990 returns, the smallest return ID
            better = (cur is None or (r["slug"] < cur["slug"] if r["src"] == SRC_IRS990 else
                      ((r["docs"] or 0), r["slug"]) > ((cur["docs"] or 0), cur["slug"])))
            if better:
                if cur is not None:
                    stats.inc(f"same_source_merge.{r['src']}")
                by_src[r["src"]] = r
            else:
                stats.inc(f"same_source_merge.{r['src']}")
        primary = by_src.get(SRC_EXPOSED) or by_src.get(SRC_RHS) or by_src[SRC_IRS990]
        key = key_of(primary["name"])
        prot = next((r["protected"] for r in members if r["protected"]), None)
        if prot is None and key in local_keys:
            prot = local_keys[key]
        names = sorted({n for r in members for n in [r["name"]] + r["aliases"]})
        g = {"key": key, "name": primary["name"], "protected": prot, "names": names,
             "extractions": {s: r["slug"] for s, r in by_src.items() if s != SRC_RHS},
             "leads": {SRC_RHS: by_src[SRC_RHS]["slug"]} if SRC_RHS in by_src else {},
             "public": public_category(members, prot)}
        dups = sorted(r["dup"] for r in members if r.get("dup"))
        if dups:
            g[DUP] = dups[0]
        ex = by_src.get(SRC_EXPOSED)
        if ex:
            g["doc_count"] = ex["docs"]
            g["flight_count"] = ex["flights"]
        if key in out:   # two groups, one key: merge (same normalised name)
            stats.inc("key_collision")
            o = out[key]
            for f in ("extractions", "leads"):
                for s, v in g[f].items():
                    o[f].setdefault(s, v)
            o["protected"] = o["protected"] or g["protected"]
            o["names"] = sorted(set(o["names"]) | set(g["names"]))
            o["public"] = o["public"] if o["public"] == g["public"] else None
            if o["protected"]:
                o["public"] = None
            continue
        out[key] = g
    stats["after_dedup"] = len(out)
    stats["overlap_exposed_and_rhs"] = sum(1 for g in out.values()
                                           if g["extractions"] and g["leads"])
    stats["exposed_only"] = sum(1 for g in out.values() if g["extractions"] and not g["leads"])
    stats["rhs_only"] = sum(1 for g in out.values() if not g["extractions"])
    return out


def public_category(members, prot):
    """The Exposed category that allows a plain name, or None (ADR-011)."""
    if prot or any(r["victim_words"] for r in members):
        return None
    cats = {r["category"] for r in members if r["src"] == SRC_EXPOSED}
    if len(cats) == 1 and next(iter(cats)) in PUBLIC_CATEGORIES:
        return next(iter(cats))
    return None


def corroborate_docs(groups, docs, stats):
    """Add doc:* extractions: registered documents whose text names the candidate."""
    for g in groups.values():
        toks = full_names(g["names"])
        if not toks:
            continue
        for src, items in docs.items():
            hit = sorted(doc for doc, idx in items if any(idx.has(t) for t in toks))
            if hit:
                g["extractions"][src] = hit[0]
                stats.inc(f"extraction.{src}")


def doj_ocr_targets(groups, existing, hash_of_key):
    """{key: full-name token lists} for every pending, unprotected candidate
    (ADR-013): one corpus pass checks all names, so the pool is not ranked."""
    out = {}
    for key, g in groups.items():
        if g["protected"]:
            continue
        cur = existing.get(key) or existing.get(hash_of_key.get(key, ""))
        if cur is not None and cur["status"] != "pending":
            continue
        toks = full_names(g["names"])
        if toks:
            out[key] = toks
    return out


def corroborate_doj_ocr(groups, result, stats):
    """Add doc:doj_ocr extractions from a _doj_ocr.ScanResult. Tesseract-row
    hits (rhowardstone's OCR) are only counted: a lead, not an extraction."""
    for key, efta in sorted(result.hits.items()):
        groups[key]["extractions"][SRC_DOJ_OCR] = efta
        stats.inc(f"extraction.{SRC_DOJ_OCR}")
    stats["doj_ocr_lead_only"] = len(set(result.lead_hits) - set(result.hits))


def carry_doj_ocr(groups, existing, local, hash_of_key, stats):
    """Without --doj-ocr, keep each pending candidate's earlier doc:doj_ocr
    value (plain record, or the local file for hashed ones), so a default
    sweep does not erase corroboration it did not re-check."""
    for key in doj_ocr_targets(groups, existing, hash_of_key):
        rec = existing.get(key)
        if rec is not None and "key_hash" not in rec:
            prev = (rec.get("extractions") or {}).get(SRC_DOJ_OCR)
        else:
            prev = ((local["hashed"].get(hash_of_key.get(key, "")) or {})
                    .get("extractions") or {}).get(SRC_DOJ_OCR)
        if prev:
            groups[key]["extractions"][SRC_DOJ_OCR] = prev
            stats.inc("doj_ocr_carried")


def duggan_targets(groups, existing, hash_of_key, top=DUGGAN_TOP):
    """Top `top` pending candidates (sweep or human) by Exposed doc count; 0 = all."""
    pool = []
    for key, g in groups.items():
        if g["protected"] or SRC_EXPOSED not in g["extractions"]:
            continue
        cur = existing.get(key) or existing.get(hash_of_key.get(key, ""))
        if cur is not None and cur["status"] != "pending":
            continue
        pool.append((-(g.get("doc_count") or 0), key))
    ranked = [k for _, k in sorted(pool)]
    return ranked[:top] if top else ranked


def corroborate_duggan(groups, targets, client, stats):
    """Add duggan_usa extractions: a hit whose people list or text has the full name."""
    for key in targets:
        g = groups[key]
        toks = full_names(g["names"])
        if not toks:
            continue
        found = set()
        for q in [g["name"]]:
            for h in _duggan_client.hits(client.search(q)):
                if not EFTA_RE.match(h["efta_id"]):
                    continue
                people = {tuple(_match.normalize(p).split()) for p in h["people"]}
                if any(tuple(t) in people for t in toks) or \
                        any(TokenIndex(h["text"]).has(t) for t in toks):
                    found.add(h["efta_id"])
        if found:
            g["extractions"][SRC_DUGGAN] = min(found)
            stats.inc(f"extraction.{SRC_DUGGAN}")
    for k, v in client.stats.items():
        stats[f"duggan_{k}"] = v
    stats["duggan_targets"] = len(targets)
    stats["duggan_key_present"] = int(client.key is not None)


# ── records ──────────────────────────────────────────────────────

def protected_record(g, salt, today):
    h = sha(salt, g["key"])
    return h, {"key": h, "key_hash": h, "status": "excluded",
               "excluded_class": g["protected"], "reason": g["protected"],
               "nominated_by": "sweep",
               "extractions": {s: sha(salt, s, v) for s, v in g["extractions"].items()},
               "last_seen": today}


def plain_record(g, today, basis):
    r = {"key": g["key"], "name": g["name"], "status": "pending", "nominated_by": "sweep",
         "public_basis": basis, "extractions": dict(g["extractions"]), "last_seen": today}
    if g["leads"]:
        r["leads"] = dict(g["leads"])
    for f in ("doc_count", "flight_count", DUP, APART):
        if f in g:
            r[f] = g[f]
    return r


def hashed_record(g, salt, today):
    h = sha(salt, g["key"])
    rec = {"key": h, "key_hash": h, "status": "pending", "nominated_by": "sweep",
           "extractions": {s: sha(salt, s, v) for s, v in g["extractions"].items()},
           "last_seen": today}
    if DUP in g:    # an entity id narrows the name: hashed like an extraction value
        rec[DUP] = sha(salt, DUP, g[DUP])
    if APART in g:
        rec[APART] = [sha(salt, APART, e) for e in g[APART]]
    return h, rec


def local_entry(g):
    e = {"name": g["name"], "key": g["key"], "extractions": dict(g["extractions"])}
    if g["leads"]:
        e["leads"] = dict(g["leads"])
    for f in ("doc_count", "flight_count", DUP, APART):
        if f in g:
            e[f] = g[f]
    return e


def merge(existing, groups, entities_matcher, local, today, stats):
    """Combine existing records with this sweep's groups."""
    salt = local["salt"]
    prot_by_key = {p["key"]: h for h, p in local["protected"].items()}
    hashed_by_key = {p["key"]: h for h, p in local["hashed"].items()}
    old_hashed = local["hashed"]
    new_hashed = {}
    out = dict(existing)

    def kept_apart(key):
        """Keep-apart decisions on this key's record: plain ids, sorted."""
        cur = out.get(key)
        ids = (cur.get(APART) if cur is not None and "key_hash" not in cur
               else (old_hashed.get(sha(salt, key)) or {}).get(APART))
        return sorted(ids or [])

    def drop_plain_sweep(key):
        cur = out.get(key)
        if cur and cur["status"] == "pending" and cur["nominated_by"] == "sweep":
            del out[key]
            stats.inc("plain_pending_now_hashed")

    for key, g in sorted(groups.items()):
        apart = kept_apart(key)
        if apart:   # a reviewer's keep-apart decision survives the rewrite
            g = {f: v for f, v in g.items() if not (f == DUP and v in apart)}
            g[APART] = apart
        if g["protected"]:
            h, rec = protected_record(g, salt, today)
            local["protected"][h] = {"name": g["name"], "key": key}
            prot_by_key[key] = h
            if h in out:
                out[h]["last_seen"] = today
                stats.inc("protected_seen")
            else:
                out[h] = rec
                stats.inc("protected_new")
            drop_plain_sweep(key)
            if key in hashed_by_key:
                out.pop(hashed_by_key[key], None)
            continue
        if key in prot_by_key:      # protected earlier (e.g. by hand in the local file)
            h = prot_by_key[key]
            if h in out:
                out[h]["last_seen"] = today
            stats.inc("protected_seen")
            continue

        cur = out.get(key)
        h = sha(salt, key)
        hcur = out.get(h)
        # Plain records a human owns or verified stay plain.
        if cur is not None and (cur["nominated_by"] == "human" or cur["status"] == "promoted"):
            cur["last_seen"] = today
            if cur["status"] != "promoted":     # fill extractions, never status (ADR-011)
                cur["extractions"] = {**(cur.get("extractions") or {}), **g["extractions"]}
                if g["leads"]:
                    cur["leads"] = {**(cur.get("leads") or {}), **g["leads"]}
                for f in ("doc_count", "flight_count"):
                    if f in g:
                        cur[f] = g[f]
            stats.inc("human_or_promoted_seen")
            continue
        human_verified = cur is not None and cur.get("public_basis") == "human_verified"
        basis = ("human_verified" if human_verified else
                 f"epstein_exposed_category:{g['public']}" if g["public"] else None)
        # A reviewer decision taken under the hash keeps the hash.
        if hcur is not None and hcur["status"] != "pending":
            basis = None
        if cur is not None and cur["status"] in ("rejected", "excluded") and basis is None \
                and not human_verified:
            basis = "keep_plain_decision"

        if basis is None:           # committed by hash only
            if hcur is not None and hcur["status"] in ("rejected", "excluded"):
                hcur["last_seen"] = today
                new_src = set(g["extractions"]) - set(hcur.get("extractions") or {})
                if new_src and hcur.get("excluded_class") not in PROTECTED:
                    _, rec = hashed_record(g, salt, today)
                    rec["extractions"] = {**hcur.get("extractions", {}), **rec["extractions"]}
                    out[h] = rec
                    stats.inc("reopened")
                else:
                    stats.inc("suppressed_seen")
            else:
                _, out[h] = hashed_record(g, salt, today)
                stats.inc("hashed_seen" if hcur is not None else "hashed_new")
            new_hashed[h] = local_entry(g)
            if out[h]["status"] != "pending":
                # A decided record keeps its committed extraction hashes, so its
                # local plain values stay too (doc:* is searched for pending
                # candidates only and comes back empty here).
                old = (old_hashed.get(h) or {}).get("extractions") or {}
                new_hashed[h]["extractions"] = {**old, **new_hashed[h]["extractions"]}
            drop_plain_sweep(key)
            continue

        if basis == "keep_plain_decision":   # older plain rejected/excluded record
            cur["last_seen"] = today
            new_src = set(g["extractions"]) - set(cur.get("extractions") or {})
            if new_src and cur.get("excluded_class") not in PROTECTED:
                # Re-opened: it is pending again, so it falls under the default (hash).
                _, out[h] = hashed_record(g, salt, today)
                new_hashed[h] = local_entry(g)
                del out[key]
                stats.inc("reopened")
            else:
                stats.inc("suppressed_seen")
            continue

        if cur is not None and cur["status"] in ("rejected", "excluded"):
            cur["last_seen"] = today
            new_src = set(g["extractions"]) - set(cur.get("extractions") or {})
            if new_src and cur.get("excluded_class") not in PROTECTED:
                rec = plain_record(g, today, basis)
                rec["extractions"] = {**cur.get("extractions", {}), **rec["extractions"]}
                out[key] = rec
                stats.inc("reopened")
            else:
                stats.inc("suppressed_seen")
            continue
        out[key] = plain_record(g, today, basis)
        stats.inc("plain_seen" if cur is not None else "plain_new")
        if hcur is not None:        # was hashed, now public: drop the hashed copy
            del out[h]

    # Hashed records not seen this run keep their old local entry.
    for h, rec in out.items():
        if rec.get("key_hash") and h not in new_hashed and h in old_hashed \
                and rec.get("excluded_class") not in PROTECTED:
            new_hashed[h] = old_hashed[h]

    # Pending sweep records not seen this run: an exact or alias match with an
    # entity drops them; a fuzzy match flags them for review (ticket 57).
    for k in sorted(out):
        r = out[k]
        if r["status"] != "pending" or r["nominated_by"] != "sweep":
            continue
        name = r.get("name") or (new_hashed.get(k) or {}).get("name")
        key = r["key"] if "name" in r else (new_hashed.get(k) or {}).get("key")
        if name is None or key in groups:
            continue
        verdict, eid = entity_dedup(entities_matcher, variants([name]))
        if eid in kept_apart(key):
            eid = None
        if verdict == "drop":
            del out[k]
            new_hashed.pop(k, None)
            stats.inc("pending_dropped_now_entity")
            continue
        flag_record(out, new_hashed, k, eid, salt)
        if eid:
            stats.inc("pending_flagged_now_entity")

    local["hashed"] = new_hashed
    return out


def flag_record(out, new_hashed, k, eid, salt):
    """Set (eid an entity id) or clear (eid None) possible_duplicate_of on
    record k: the plain id on a plain record; on a hashed one, its hash in the
    committed record and the plain id in the local entry. Records are
    replaced, not mutated, so `existing` and the old local file are untouched."""
    r = {f: v for f, v in out[k].items() if f != DUP}
    if "key_hash" in r:
        e = {f: v for f, v in new_hashed[k].items() if f != DUP}
        if eid:
            r[DUP], e[DUP] = sha(salt, DUP, eid), eid
        new_hashed[k] = e
    elif eid:
        r[DUP] = eid
    out[k] = r


# ── output ───────────────────────────────────────────────────────

FIELD_ORDER = ("name", "status", "reason", "excluded_class", "nominated_by", "public_basis",
               "extractions", "leads", "key_hash", "doc_count", "flight_count",
               "proposed_connection", "promoted_as", DUP, APART, "last_seen")


def cue_val(v):
    if isinstance(v, dict):
        return "{" + ", ".join(f"{cue_label(k)}: {cue_val(v[k])}" for k in sorted(v)) + "}"
    return json.dumps(v, ensure_ascii=False)


def cue_label(k):
    return k if re.match(r"^[A-Za-z][A-Za-z0-9_]*$", k) else json.dumps(k)


def render_block(records):
    # A blank line between records stops `cue fmt` from aligning every
    # label to the longest key, so adding one record never rewrites the rest.
    recs = []
    for k in sorted(records):
        r = records[k]
        fields = [f"{f}: {cue_val(r[f])}" for f in FIELD_ORDER if f in r]
        recs.append(f"\t{cue_label(k)}: {{{', '.join(fields)}}}")
    return "\n".join([BEGIN, "candidates: {", "\n\n".join(recs), "}", END])


def write(records):
    text = OUT.read_text()
    a, b = text.find(BEGIN), text.find(END)
    if a < 0 or b < 0 or b < a:
        sys.exit(f"ERROR: GENERATED markers missing in {OUT}")
    new = text[:a] + render_block(records) + text[b + len(END):]
    with tempfile.TemporaryDirectory() as d:
        tmp = pathlib.Path(d) / "candidates.cue"
        tmp.write_text(new)
        r = subprocess.run(cue_cmd() + ["fmt", str(tmp)], capture_output=True, text=True)
        if r.returncode:
            sys.exit(f"ERROR: cue fmt failed:\n{r.stderr}")
        formatted = tmp.read_text()
    if formatted != text:
        OUT.write_text(formatted)
        return True
    return False


def privacy_guard(records, local):
    """No committed record may carry a name that is hashed elsewhere."""
    hashed_names = {_match.normalize(p["name"]) for p in local["hashed"].values()} | \
                   {_match.normalize(p["name"]) for p in local["protected"].values()}
    for k, r in records.items():
        if "name" in r and _match.normalize(r["name"]) in hashed_names:
            sys.exit(f"ERROR: plain record {k!r} shares a name with a hashed record; not writing")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--date", help="sweep date for last_seen (default: today, UTC)")
    ap.add_argument("--duggan", action="store_true",
                    help="query DugganUSA for uncached names (needs a key; see _duggan_client.py)")
    ap.add_argument("--duggan-top", type=int, default=DUGGAN_TOP, metavar="N",
                    help=f"corroborate the top N pending candidates by doc count (default {DUGGAN_TOP}; 0 = all)")
    ap.add_argument("--doj-ocr", action="store_true",
                    help="search the DOJ OCR corpus (SRC-023) for every pending candidate; "
                         "needs .cache/doj-ocr from scripts/doj_ocr_fetch.py")
    ap.add_argument("--refresh-registry", action="store_true",
                    help="re-download the rhowardstone registry into .cache/rhowardstone/")
    args = ap.parse_args()
    today = args.date or datetime.now(timezone.utc).strftime("%Y-%m-%d")
    if not re.match(r"^\d{4}-\d{2}-\d{2}$", today):
        sys.exit("ERROR: --date must be YYYY-MM-DD")

    entities = _match.load_entities()
    registered = set(_match.cue_export("documents"))
    persons, emeta = load_exposed()
    registry, rmeta = load_registry(args.refresh_registry)
    existing = load_existing()
    local = load_local()
    if any(r.get("key_hash") for r in existing.values()) and not local["salt"]:
        sys.exit(f"ERROR: candidates.cue has hashed records but {LOCAL} "
                 "(salt) is missing. Restore it; a new salt would duplicate every hashed record.")
    if not local["salt"]:
        local["salt"] = secrets.token_hex(32)
    local_keys = {}
    for h, p in local["protected"].items():
        rec = existing.get(h)
        local_keys[p["key"]] = (rec or {}).get("excluded_class", "victim_not_self_identified")
    hash_of_key = {p["key"]: h for h, p in local["hashed"].items()}

    stats = Stats()
    irs = irs990_records(registered, stats=stats)
    stats["irs990_people"] = len(irs or [])
    groups = sweep(entities, person_records(persons, registry) + (irs or []), local_keys, stats)
    if irs is None:
        carry_irs990(groups, existing, local, hash_of_key, stats)
    docs, dstats = load_doc_texts(registered)
    stats.update(dstats)
    corroborate_docs(groups, docs, stats)
    if args.doj_ocr:
        try:
            paths = _doj_ocr.verify_cache()
        except _doj_ocr.CacheError as e:
            sys.exit(f"ERROR: --doj-ocr: {e}")
        targets = doj_ocr_targets(groups, existing, hash_of_key)
        t0 = time.monotonic()
        res = _doj_ocr.scan(paths, targets)
        stats["doj_ocr_scan_seconds"] = round(time.monotonic() - t0)
        stats["doj_ocr_targets"] = len(targets)
        for k, v in res.stats.items():
            stats[f"doj_ocr_{k}"] = v
        corroborate_doj_ocr(groups, res, stats)
    else:
        carry_doj_ocr(groups, existing, local, hash_of_key, stats)
    client = _duggan_client.Client(online=args.duggan)
    corroborate_duggan(groups, duggan_targets(groups, existing, hash_of_key, args.duggan_top), client, stats)

    ents = [{"id": k, **v} for k, v in entities.items()]
    ematcher = _match.Matcher(ents, _match.entity_names, ident=lambda e: e["id"])
    records = merge(existing, groups, ematcher, local, today, stats)
    hash_irs990_on_plain(records, local["salt"], stats)
    keep_dates(records, existing, stats)
    privacy_guard(records, local)

    pend = [r for r in records.values() if r["status"] == "pending"]
    stats["records_total"] = len(records)
    stats["pending"] = len(pend)
    stats["pending_plain"] = sum(1 for r in pend if "name" in r)
    stats["pending_hashed"] = sum(1 for r in pend if "key_hash" in r)
    stats["pending_ge2_extractions"] = sum(1 for r in pend if len(r["extractions"]) >= 2)
    stats["pending_ge2_extractions_plain"] = sum(1 for r in pend if len(r["extractions"]) >= 2
                                                 and "name" in r)
    for r in pend:
        if "public_basis" in r:
            stats.inc(f"public_basis.{r['public_basis']}")
    print(f"Exposed: {emeta['path']} ({emeta['rows']} rows, sha256 {emeta['sha256'][:12]}…)", file=sys.stderr)
    print(f"rhowardstone: {rmeta['path']} ({rmeta['rows']} rows, sha256 {rmeta['sha256'][:12]}…)", file=sys.stderr)
    for k in sorted(stats):
        print(f"  {k}: {stats[k]}", file=sys.stderr)   # counts only, never names

    if args.dry_run:
        return
    wrote_local = write_local(local)
    changed = write(records)
    print(f"{LOCAL}: {'written' if wrote_local else 'unchanged'}", file=sys.stderr)
    print(f"{OUT.relative_to(REPO)}: {'written' if changed else 'unchanged'}", file=sys.stderr)


if __name__ == "__main__":
    main()
