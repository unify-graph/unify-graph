#!/usr/bin/env python3
"""Shared name matcher for every sweep (ADR-004: match on name + aliases).

One place for:

* load_entities(): entities read live from CUE (`cue export -e entities .`),
  aliases included. Never the gitignored, possibly stale site/data output.
* normalize(): case, diacritics, punctuation and honorifics. Generational
  suffixes (Jr, Sr, II, III) and titles such as Prince or Duke are KEPT, so
  "Donald Trump Jr." never normalises to "donald trump" and the alias
  "Prince Andrew" never collapses to a bare "andrew".
* Matcher: entity name + aliases against source names (+ source aliases).
  Exact normalised match first, then fuzzy (difflib ratio >= 0.85; never
  across a Jr/Sr/II/III difference). It never takes a top-1 on a tie: two
  distinct source records in the best exact tier, or two fuzzy candidates
  within TIE_MARGIN, are reported as ambiguous, not matched.
  One-token names ("Trump", "Ross", "Barclays") match only exactly, never
  fuzzily, so a surname-only source entry cannot attach to a full name
  (ADR-004 surname-only exclusion); "Barclays" still matches "Barclays".
* tokens() / names_agree(): the conservative agreement check used by the
  reconcile guards (reconcile_common.py). Kept byte-for-byte equivalent to
  the original: it only gates the exact-QID auto-accept path.
* doc_tokens() / name_at() / ends_name(): full names in document text. A
  name does not count when a generational suffix or, for a person, an
  organisation head word (ORG_HEADS: "Gates Foundation") follows it.

Self-test: python3 scripts/_match.py --selftest (the document guards are
tested in scripts/test_match.py; both run under `just match-test`)
"""
from __future__ import annotations

import difflib
import json
import re
import shutil
import subprocess
import sys
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Dict, Iterable, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parent.parent

FUZZY_THRESHOLD = 0.85
TIE_MARGIN = 0.02

# Only forms of address. Titles that identify a person (Prince, Duke, Lord X
# as a peerage) and generational suffixes are deliberately absent.
HONORIFICS = {"mr", "mrs", "ms", "mx", "miss", "dr", "prof", "sir", "dame",
              "hon", "honorable", "rev", "reverend"}


# ── loading ──────────────────────────────────────────────────────

def _cue_cmd() -> List[str]:
    if shutil.which("mise"):
        return ["mise", "exec", "--", "cue"]
    return ["cue"]


def cue_export(expr: str) -> dict:
    """Export one expression from the root `creeps` package as JSON."""
    out = subprocess.run(
        _cue_cmd() + ["export", "-e", expr, "."],
        cwd=REPO_ROOT, check=True, capture_output=True, text=True,
    )
    return json.loads(out.stdout)


def load_entities() -> Dict[str, dict]:
    """All entities, keyed by id, with `name` and optional `aliases`."""
    return cue_export("entities")


def entity_names(entity: dict) -> List[str]:
    """The entity's name followed by its aliases."""
    return [entity["name"]] + list(entity.get("aliases") or [])


# ── normalisation ────────────────────────────────────────────────

def _ascii(s: str) -> str:
    # Dash punctuation (Unicode category Pd: em/en dash, non-breaking hyphen,
    # ...) separates words like an ASCII hyphen. The ASCII fold below would
    # drop it and glue "Giuffre—a" into "giuffrea" (ticket 79). Other
    # punctuation keeps its old behaviour (a curly apostrophe is still dropped).
    s = "".join(" " if unicodedata.category(c) == "Pd" else c for c in s)
    return unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()


def normalize(name: str) -> str:
    """Lowercase, strip diacritics/punctuation/leading honorifics.

    "Dr. José  O'Neil-Smith" -> "jose oneil smith". Honorifics are dropped
    only if at least two tokens remain.
    """
    s = (name if name.isascii() else _ascii(name)).lower()
    s = s.replace("'", "").replace("’", "")
    s = re.sub(r"[^a-z0-9]+", " ", s)
    toks = s.split()
    while toks and toks[0] in HONORIFICS and len(toks) > 2:
        toks = toks[1:]
    return " ".join(toks)


SUFFIXES = {"jr", "sr", "ii", "iii", "iv"}


def _suffixes(key: str) -> set:
    return set(key.split()) & SUFFIXES


def fuzzable(key: str) -> bool:
    """At least two tokens: one-token names never match fuzzily."""
    return len(key.split()) >= 2


# ── full names in document text (ADR-011) ────────────────────────

_POSSESSIVE = re.compile(r"(?<=\w)['’]s\b")


def _strip_line_no(ln: str) -> str:
    """Same result as re.sub(r"\\s+\\d{1,2}\\s*$", "", ln), in linear time
    (that regex is quadratic on long whitespace runs, common in OCR text)."""
    s = ln.rstrip()
    k = len(s)
    d = 0
    while d < 3 and d < k and s[k - 1 - d].isdecimal():
        d += 1
    if d in (1, 2) and k - d - 1 >= 0 and s[k - d - 1].isspace():
        return s[:k - d].rstrip()
    return ln


def split_possessive(text: str) -> str:
    """Possessive 's as its own word: "Elon Musk's" -> "Elon Musk s"
    (normalize() alone gives "musks"). The "s" keeps "Epstein's bank" from
    reading as "Epstein Bank" (ends_name)."""
    return _POSSESSIVE.sub(" s", text)


def doc_tokens(text: str) -> List[str]:
    """A document's text as one normalised token stream: line breaks joined,
    transcript line numbers at line ends removed, possessive 's split off
    (split_possessive). Every document source of candidate_sweep.py searches
    this form."""
    text = "\n".join(_strip_line_no(ln) for ln in text.splitlines())
    return normalize(split_possessive(text)).split()


# Organisation head words (ticket 36). A person's name directly before one is
# part of an organisation's name: "Bill and Melinda Gates Foundation" does not
# name Melinda Gates. Small and explicit on purpose; "co" is left out because
# normalize() turns "co-chair" into "co chair".
ORG_HEADS = frozenset({"foundation", "trust", "fund", "institute", "group", "inc",
                       "llc", "ltd", "corp", "corporation", "bank", "plc", "lp"})


def is_person(entity: dict) -> bool:
    """The entity's @type includes Person (the head-word guard is for people)."""
    return "Person" in (entity.get("@type") or {})


def ends_name(name: List[str], nxt: str, *, person: bool) -> bool:
    """`name` (normalised tokens) may end before the token `nxt` ("" at the
    end of the text). False when `nxt` makes the name part of a longer one:
    a generational suffix ("John Smith Jr." is not "John Smith") or, for a
    person's name, an organisation head word ("Gates Foundation"). A name
    that itself ends in such a word is not cut short by the next one.

    Tokens carry no case or punctuation, so a head word starting the next
    sentence ("... Maxwell. Trust was ...") also cuts the name: a miss, never
    a false match."""
    if nxt in SUFFIXES and name[-1] not in SUFFIXES:
        return False
    return not (person and nxt in ORG_HEADS and name[-1] not in ORG_HEADS)


def name_at(doc: List[str], i: int, name: List[str]) -> bool:
    """A person's `name` (normalised tokens) occurs in `doc` at position i,
    not cut short by a following suffix or organisation head word
    (ends_name). Every caller searches for candidates, who are people."""
    n = len(name)
    if doc[i:i + n] != name:
        return False
    return ends_name(name, doc[i + n] if i + n < len(doc) else "", person=True)


# ── reconcile agreement check (moved from reconcile_common) ──────

_STOP = {"the", "of", "and", "inc", "llc", "ltd", "co", "corp", "company",
         "group", "jr", "sr", "ii", "iii", "mr", "mrs", "dr", "sir", "lord"}


def tokens(s: str) -> set:
    s = _ascii(s)
    out = set()
    for raw in s.lower().replace("-", " ").replace(".", " ").replace(",", " ").split():
        t = "".join(ch for ch in raw if ch.isalnum())
        if len(t) > 2 and t not in _STOP:
            out.add(t)
    return out


def names_agree(entity_name: str, candidate_names: Iterable[str]) -> bool:
    """True when the candidate carries the entity's surname-ish tokens.

    Every significant token of the entity's name must appear in at least
    one candidate name. Conservative on purpose: a miss sends the
    candidate to review, it never rejects it. Takes the entity's display
    name only, not its aliases: it gates an auto-accept path.
    """
    want = tokens(entity_name)
    if not want:
        return False
    for n in candidate_names:
        if want <= tokens(n):
            return True
    return False


# ── matcher ──────────────────────────────────────────────────────

@dataclass
class Match:
    record: object          # the source record
    method: str             # "exact" | "alias" | "fuzzy"
    score: float
    entity_name: str        # which of the entity's names matched
    source_name: str        # which source name matched


@dataclass
class Result:
    matches: Dict[str, Match]
    ambiguous: Dict[str, List[str]]   # entity id -> competing source names
    unmatched: List[str]              # entity ids (ambiguous ones included)


class Matcher:
    """Index a list of source records by normalised name (+ their aliases).

    `names_of(record)` returns the record's names, primary name first;
    `ident(record)` returns a stable identity so one record listed under two
    names is not a tie.
    """

    def __init__(self, records: Iterable, names_of: Callable[[object], Iterable[str]],
                 ident: Callable[[object], object] = id):
        self.ident = ident
        # key -> ident -> (record, source name, 0 if primary name else 1)
        self.index: Dict[str, Dict[object, Tuple[object, str, int]]] = {}
        for r in records:
            for j, n in enumerate(names_of(r)):
                k = normalize(n or "")
                if k:
                    slot = self.index.setdefault(k, {})
                    rid = ident(r)
                    if rid not in slot or slot[rid][2] > min(j, 1):
                        slot[rid] = (r, n, min(j, 1))
        self.fuzzy_keys = [k for k in self.index if fuzzable(k)]

    def match_one(self, names: List[str]) -> Tuple[Optional[Match], List[str]]:
        """Match one entity's names (display name first). Returns
        (match, competing source names if ambiguous)."""
        keys = [(i, n, normalize(n)) for i, n in enumerate(names)]
        keys = [(i, n, k) for i, n, k in keys if k]

        # Pass 1: exact. Hits are ranked by tier: the entity's display name
        # before its aliases, then the source's primary name before the
        # source's own aliases. Sources list one person twice ("Ken Starr"
        # and "Kenneth Starr" aka "Ken Starr"); the tiers pick the record
        # filed under that exact name. Two distinct records in the best tier
        # are a tie: ambiguous, never matched.
        tiers: Dict[Tuple[int, int], Dict[object, Tuple[object, str, str, int]]] = {}
        for i, n, k in keys:
            for rid, (rec, sname, alias) in self.index.get(k, {}).items():
                tiers.setdefault((i, alias), {}).setdefault(rid, (rec, sname, n, i))
        if tiers:
            best = tiers[min(tiers)]
            if len(best) == 1:
                rec, sname, n, i = next(iter(best.values()))
                return Match(rec, "exact" if i == 0 else "alias", 1.0, n, sname), []
            return None, sorted(h[1] for h in best.values())

        # Pass 2: fuzzy over all names; refuse ties between distinct records.
        best: Dict[object, Tuple[float, object, str, str]] = {}
        for _, n, k in keys:
            if not fuzzable(k):
                continue
            for sk in difflib.get_close_matches(k, self.fuzzy_keys, n=5, cutoff=FUZZY_THRESHOLD):
                if _suffixes(sk) != _suffixes(k):
                    continue  # Donald Trump vs Donald Trump Jr.: a namesake, not a typo
                score = difflib.SequenceMatcher(None, k, sk).ratio()
                for rid, (rec, sname, _alias) in self.index[sk].items():
                    if rid not in best or score > best[rid][0]:
                        best[rid] = (score, rec, n, sname)
        if not best:
            return None, []
        ranked = sorted(best.values(), key=lambda t: -t[0])
        if len(ranked) > 1 and ranked[1][0] >= ranked[0][0] - TIE_MARGIN:
            return None, [t[3] for t in ranked if t[0] >= ranked[0][0] - TIE_MARGIN]
        score, rec, n, sname = ranked[0]
        return Match(rec, "fuzzy", score, n, sname), []

    def match_entities(self, entities: Dict[str, dict]) -> Result:
        matches, ambiguous, unmatched = {}, {}, []
        for eid in sorted(entities):
            m, competing = self.match_one(entity_names(entities[eid]))
            if m:
                matches[eid] = m
            else:
                unmatched.append(eid)
                if competing:
                    ambiguous[eid] = competing
        return Result(matches, ambiguous, unmatched)


def best_result(entity: dict, results: List[dict], name_key: str = "name") -> Tuple[Optional[dict], float, List[str]]:
    """Pick one search result for one entity (search-API sweeps).

    Returns (result, score, competing names). No top-1 on ties.
    """
    m = Matcher(results, lambda r: [r.get(name_key, "")],
                ident=lambda r: r.get("id") or id(r))
    hit, competing = m.match_one(entity_names(entity))
    if hit:
        return hit.record, hit.score, []
    return None, 0.0, competing


# ── self-test ────────────────────────────────────────────────────

def _selftest() -> int:
    import unittest

    ENTS = {
        "prince_andrew": {"name": "Andrew Mountbatten-Windsor",
                          "aliases": ["Prince Andrew", "Duke of York"]},
        "ken_starr": {"name": "Ken Starr", "aliases": ["Kenneth Starr"]},
        "pam_bondi": {"name": "Pam Bondi", "aliases": ["Pamela Bondi", "Pamela J. Bondi"]},
        "eva_dubin": {"name": "Eva Dubin", "aliases": ["Eva Andersson-Dubin"]},
        "trump": {"name": "Donald Trump"},
        "steve_cohen": {"name": "Steve Cohen", "aliases": ["Steven A. Cohen"]},
    }

    class T(unittest.TestCase):
        def m(self, recs):
            return Matcher(recs, lambda r: [r["name"]] + r.get("aliases", []),
                           ident=lambda r: r["slug"]).match_entities(ENTS)

        def test_normalize(self):
            self.assertEqual(normalize("Dr. José  O'Neil-Smith"), "jose oneil smith")
            self.assertEqual(normalize("Pamela J. Bondi"), "pamela j bondi")
            self.assertEqual(normalize("Donald Trump Jr."), "donald trump jr")
            self.assertEqual(normalize("Prince Andrew"), "prince andrew")
            self.assertEqual(normalize("Sir Richard"), "sir richard")  # 2 tokens kept

        def test_four_known_misses(self):
            r = self.m([
                {"slug": "kenneth-starr", "name": "Kenneth Starr"},
                {"slug": "pamela-j-bondi", "name": "Pamela J. Bondi"},
                {"slug": "eva-andersson-dubin", "name": "Eva Andersson-Dubin"},
                {"slug": "prince-andrew", "name": "Prince Andrew"},
            ])
            for eid, slug in [("ken_starr", "kenneth-starr"), ("pam_bondi", "pamela-j-bondi"),
                              ("eva_dubin", "eva-andersson-dubin"), ("prince_andrew", "prince-andrew")]:
                self.assertIn(eid, r.matches, eid)
                self.assertEqual(r.matches[eid].record["slug"], slug)
                self.assertEqual(r.matches[eid].method, "alias")

        def test_source_aliases(self):
            r = self.m([{"slug": "x", "name": "Andrew Windsor", "aliases": ["Duke of York"]}])
            self.assertEqual(r.matches["prince_andrew"].record["slug"], "x")

        def test_jr_is_not_trump(self):
            r = self.m([{"slug": "jr", "name": "Donald Trump Jr."}])
            self.assertNotIn("trump", r.matches)

        def test_bare_names_never_match(self):
            r = self.m([{"slug": "a", "name": "Andrew"}, {"slug": "t", "name": "Trump"},
                        {"slug": "t2", "name": "Trumpp"}])
            self.assertEqual(r.matches, {})

        def test_one_token_exact_still_matches(self):
            r = Matcher([{"id": "b", "name": "Barclays"}, {"id": "c", "name": "Barclay"}],
                        lambda x: [x["name"]], ident=lambda x: x["id"]).match_entities(
                {"barclays": {"name": "Barclays"}, "hsbc": {"name": "HSBC"}})
            self.assertEqual(r.matches["barclays"].record["id"], "b")
            self.assertNotIn("hsbc", r.matches)

        def test_duplicate_source_key_is_ambiguous(self):
            r = self.m([{"slug": "c1", "name": "Steve Cohen"}, {"slug": "c2", "name": "Steve  Cohen"}])
            self.assertNotIn("steve_cohen", r.matches)
            self.assertIn("steve_cohen", r.ambiguous)

        def test_display_name_outranks_alias(self):
            r = self.m([{"slug": "c1", "name": "Steve Cohen"}, {"slug": "c2", "name": "Steven A. Cohen"}])
            self.assertEqual(r.matches["steve_cohen"].record["slug"], "c1")
            self.assertEqual(r.matches["steve_cohen"].method, "exact")

        def test_source_duplicates_prefer_primary_name(self):
            # rhowardstone lists "Ken Starr" and "Kenneth Starr" (aka "Ken Starr")
            r = self.m([{"slug": "kenneth-starr", "name": "Kenneth Starr", "aliases": ["Ken Starr"]},
                        {"slug": "ken-starr", "name": "Ken Starr"},
                        {"slug": "duke-of-york", "name": "Duke of York"},
                        {"slug": "prince-andrew", "name": "Prince Andrew", "aliases": ["Duke of York"]}])
            self.assertEqual(r.matches["ken_starr"].record["slug"], "ken-starr")
            self.assertEqual(r.matches["prince_andrew"].record["slug"], "prince-andrew")

        def test_fuzzy_tie_refused(self):
            r = Matcher([{"id": 1, "name": "Jon Smithe"}, {"id": 2, "name": "Jon Smitha"}],
                        lambda x: [x["name"]], ident=lambda x: x["id"]).match_entities(
                {"s": {"name": "Jon Smith"}})
            self.assertNotIn("s", r.matches)
            self.assertIn("s", r.ambiguous)

        def test_fuzzy_single(self):
            hit, score, _ = best_result({"name": "Ghislaine Maxwel"},
                                        [{"id": 1, "name": "Ghislaine Maxwell"}])
            self.assertEqual(hit["id"], 1)
            self.assertGreater(score, 0.9)

        def test_names_agree_unchanged(self):
            self.assertTrue(names_agree("Donald Trump", ["Donald John Trump"]))
            self.assertFalse(names_agree("Bill Gates", ["Billy Bates"]))

    suite = unittest.defaultTestLoader.loadTestsFromTestCase(T)
    ok = unittest.TextTestRunner(verbosity=1).run(suite).wasSuccessful()
    return 0 if ok else 1


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        sys.exit(_selftest())
    print(__doc__)
