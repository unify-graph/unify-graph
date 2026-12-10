"""Tests for scripts/check_site_data.py: cd scripts && python3 -m unittest test_check_site_data"""
import json
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_site_data as csd  # noqa: E402
import enrichment_allowlist as allowlist  # noqa: E402
import propublica_enrich  # noqa: E402
import wikidata_enrich  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parent.parent

CLEAN = {"bill_clinton": {"qid": "Q1124", "properties": {"occupation": ["lawyer"], "industry": ["email"]}}}


class SiteData(unittest.TestCase):
    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())

    def write_wd(self, data):
        (self.dir / "wikidata_enriched.json").write_text(json.dumps(data))

    def run_check(self):
        return list(csd.problems(self.dir))

    def test_empty_dir_ok(self):
        self.assertEqual(self.run_check(), [])

    def test_clean_wikidata_ok(self):
        # the word "email" as a value is fine; only the key and addresses are not
        self.write_wd(CLEAN)
        self.assertEqual(self.run_check(), [])

    def test_propublica_file_fails(self):
        (self.dir / "propublica_enriched.json").write_text("{}")
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("propublica_enriched.json", p[0])

    def test_empty_export_fails(self):
        # graph.gexf once built as 0 bytes without failing the build (ticket 65)
        (self.dir / "graph.gexf").write_bytes(b"")
        (self.dir / "graph.json").write_text("{}")
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("graph.gexf", p[0])
        self.assertIn("empty", p[0])

    def test_forbidden_keys_fail(self):
        for key in sorted(csd.FORBIDDEN_KEYS):
            with self.subTest(key=key):
                self.write_wd({"x": {"properties": {key: ["Someone"]}}})
                p = self.run_check()
                self.assertEqual(len(p), 1)
                self.assertIn(repr(key), p[0])

    def test_email_value_fails(self):
        self.write_wd({"x": {"properties": {"employer": ["mailto:someone@example.org"]}}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("email-shaped", p[0])

    def test_unexpected_property_fails(self):
        self.write_wd({"x": {"qid": "Q1", "properties": {"occupation": ["a"], "net_worth": ["1"]}}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("'net_worth' not allowlisted", p[0])

    def test_unexpected_record_key_fails(self):
        self.write_wd({"x": {"qid": "Q1", "properties": {}, "notes": "hi"}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("'notes' not allowlisted", p[0])

    def test_committed_enrichment_is_allowlisted(self):
        # the file build.sh copies to site/data passes the check today
        src = REPO / "scripts" / "wikidata_enriched.json"
        self.write_wd(json.loads(src.read_text(encoding="utf-8")))
        self.assertEqual(self.run_check(), [])

    def test_main_exit_codes(self):
        self.write_wd(CLEAN)
        self.assertEqual(csd.main(["x", str(self.dir)]), 0)
        (self.dir / "propublica_enriched.json").write_text("{}")
        self.assertEqual(csd.main(["x", str(self.dir)]), 1)


class Allowlist(unittest.TestCase):
    def test_wikidata_script_reads_allowlist(self):
        self.assertEqual(wikidata_enrich.PERSON_PROPS, allowlist.wikidata_props("person"))
        self.assertEqual(wikidata_enrich.ORG_PROPS, allowlist.wikidata_props("organization"))
        self.assertEqual(wikidata_enrich.EXT_ID_PROPS, allowlist.wikidata_props("external_id"))

    def test_wikidata_query_uses_only_allowlisted_props(self):
        sent = []

        def fake_query(q):
            sent.append(q)
            return [
                {"entity": {"type": "uri", "value": "http://www.wikidata.org/entity/Q1"},
                 "prop": {"type": "uri", "value": "http://www.wikidata.org/prop/direct/P106"},
                 "val": {"type": "literal", "value": "lawyer"}},
                {"entity": {"type": "uri", "value": "http://www.wikidata.org/entity/Q1"},
                 "prop": {"type": "uri", "value": "http://www.wikidata.org/prop/direct/P968"},
                 "val": {"type": "literal", "value": "mailto:x@example.org"}},
            ]
        orig_q, orig_sleep = wikidata_enrich.sparql_query, wikidata_enrich.time.sleep
        wikidata_enrich.sparql_query, wikidata_enrich.time.sleep = fake_query, lambda _s: None
        try:
            out = wikidata_enrich.batch_enrich({"x": "Q1"})
        finally:
            wikidata_enrich.sparql_query, wikidata_enrich.time.sleep = orig_q, orig_sleep
        pids = set(sent[0].split("VALUES ?prop {")[1].split("}")[0].split())
        self.assertEqual(pids, {f"wdt:{p}" for p in allowlist.wikidata_props()})
        self.assertEqual(out, {"x": {"qid": "Q1", "properties": {"occupation": ["lawyer"]}}})

    def test_propublica_reads_allowlist(self):
        payload = {"organization": {"ein": 1, "name": "N", "officer_name": "secret"},
                   "filings_with_data": [{"tax_prd_yr": 2020, "pdf_url": "u"}]}
        orig = propublica_enrich.api_get
        propublica_enrich.api_get = lambda _url: payload
        try:
            d = propublica_enrich.get_org_detail("1")
        finally:
            propublica_enrich.api_get = orig
        self.assertEqual(set(d), set(allowlist.PROPUBLICA_ORG) | {"filings"})
        self.assertEqual(set(d["filings"][0]), set(allowlist.PROPUBLICA_FILING))

    def test_never_family_or_email(self):
        self.assertFalse(allowlist.wikidata_keys() & csd.FORBIDDEN_KEYS)
        self.assertFalse({"P451", "P26", "P22", "P25", "P40", "P3373", "P968"} & set(allowlist.wikidata_props()))

    def test_every_entry_has_reason(self):
        entries = [e for g in allowlist.WIKIDATA.values() for e in g.values()]
        entries += list(allowlist.PROPUBLICA_ORG.values()) + list(allowlist.PROPUBLICA_FILING.values())
        for key, reason in entries:
            with self.subTest(key=key):
                self.assertTrue(reason.strip())


if __name__ == "__main__":
    unittest.main()
