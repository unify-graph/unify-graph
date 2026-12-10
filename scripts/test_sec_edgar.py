"""Tests for sec_edgar.py --offline against a cache that misses names (ticket 54):
cd scripts && python3 -m unittest test_sec_edgar

Synthetic entities, names and CIKs in a temp cache; the network is blocked
and the real $UNIFY_CACHE_DIR is never touched.
"""
import io
import json
import os
import pathlib
import sys
import tempfile
import unittest
import urllib.request
from contextlib import redirect_stderr
from datetime import datetime, timezone
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
# cache_dir() runs at import: point it at a temp root, then restore the env.
with tempfile.TemporaryDirectory() as _root, \
        mock.patch.dict(os.environ, {"UNIFY_CACHE_DIR": _root}):
    import sec_edgar  # noqa: E402

# Synthetic organisations.
ENTS = {
    # Cached display name; uncached alias. Wikidata and EDGAR agree on 0000000001.
    "acme": {"@type": {"Organization": True}, "name": "Acme Widgets",
             "aliases": ["Acme Gadgets"], "external_ids": {"wikidata": "Q901"}},
    # No Wikidata CIK; the cached name is an exact unique EDGAR match, but the
    # alias search is missing, so uniqueness is unproven.
    "beta": {"@type": {"Organization": True}, "name": "Beta Holdings Co",
             "aliases": ["Beta Hold"], "external_ids": {"wikidata": "Q902"}},
    # Confirmed in review; its submissions record is not cached.
    "gamma": {"@type": {"Organization": True}, "name": "Gamma Trust",
              "external_ids": {"wikidata": "Q903"}},
    # Not yet accepted; Wikidata and the cached name agree on 0000000005, but
    # the alias search (which could find a competing exact match) is missing.
    "epsilon": {"@type": {"Organization": True}, "name": "Epsilon Capital",
                "aliases": ["Epsilon Cap"], "external_ids": {"wikidata": "Q905"}},
    # Nothing cached at all (no search, no Wikidata claims); an accepted CIK.
    "delta": {"@type": {"Organization": True}, "name": "Delta Partners",
              "external_ids": {"wikidata": "Q904"}},
}
OLD = {"acme": "0000000001", "delta": "0000000004"}
REVIEWS = {"gamma": {"confirmed": "0000000003"}}
STAMP = datetime(2025, 3, 4, 12, 0, tzinfo=timezone.utc).timestamp()


def put(kind, key, body):
    """Write a cached response under the (patched) sec_edgar.CACHE."""
    p = sec_edgar.CACHE / "wikidata" / key if kind == "wikidata" else sec_edgar.cache_name(kind, key)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(body if isinstance(body, str) else json.dumps(body), encoding="utf-8")
    os.utime(p, (STAMP, STAMP))


def efts_body(*hits):
    return {"hits": {"hits": [{"_id": cik, "_source": {"entity": n}} for cik, n in hits]}}


def claims(cik=None):
    c = [{"mainsnak": {"datavalue": {"value": cik}}, "rank": "normal"}] if cik else []
    return {"claims": {"P5531": c} if c else {}}


class OfflineMissingNames(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.cache = pathlib.Path(self.tmp.name) / "sec"
        patches = [mock.patch.object(sec_edgar, "CACHE", self.cache),
                   mock.patch.object(sec_edgar, "OFFLINE", [True]),
                   mock.patch.object(urllib.request, "urlopen",
                                     side_effect=AssertionError("network used offline"))]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)
        self.addCleanup(self.tmp.cleanup)
        put("tickers", "company_tickers", {})
        put("wikidata", "p5531_0.json",
            {"entities": {"Q901": claims("1"), "Q902": claims(), "Q903": claims(),
                          "Q905": claims("5")}})
        put("efts", "Epsilon Capital", efts_body(("5", "EPSILON CAPITAL LLC")))
        put("browse", "Epsilon Capital", "")
        put("submissions", "0000000005", {"name": "EPSILON CAPITAL LLC"})
        put("efts", "Acme Widgets", efts_body(("1", "ACME WIDGETS INC")))
        put("browse", "Acme Widgets", "")
        put("submissions", "0000000001", {"name": "ACME WIDGETS INC"})
        put("efts", "Beta Holdings Co", efts_body(("2", "BETA HOLDINGS CO")))
        put("browse", "Beta Holdings Co", "")
        put("submissions", "0000000002", {"name": "BETA HOLDINGS CO"})
        err = io.StringIO()
        with redirect_stderr(err):
            self.res = sec_edgar.sweep(ENTS, REVIEWS, OLD)
        self.err = err.getvalue()

    def test_missing_name_warns_instead_of_failing(self):
        self.assertIn("'Acme Gadgets'", self.err)
        self.assertIn("'Beta Hold'", self.err)
        self.assertIn("Q904", self.err)

    def test_cross_checked_cik_still_found_from_the_cached_names(self):
        self.assertEqual(self.res.final["acme"], "0000000001")
        self.assertTrue(self.res.comments["acme"][0].startswith("EDGAR + Wikidata agree"))

    def test_confirmed_review_kept_without_its_submissions_record(self):
        self.assertEqual(self.res.final["gamma"], "0000000003")

    def test_accepted_cik_kept_when_nothing_is_cached(self):
        self.assertEqual(self.res.final["delta"], "0000000004")

    def test_no_new_edgar_only_cik_when_a_search_was_skipped(self):
        self.assertNotIn("beta", self.res.final)
        self.assertTrue(any(h.startswith("beta ") and "not cached" in h for h in self.res.human))

    def test_no_new_cross_checked_cik_when_a_search_was_skipped(self):
        self.assertNotIn("epsilon", self.res.final)
        self.assertTrue(any(h.startswith("epsilon ") and "not cached" in h for h in self.res.human))

    def test_retrieved_date_is_the_cache_date(self):
        self.assertEqual(self.res.stamp, "2025-03-04")


if __name__ == "__main__":
    unittest.main()
